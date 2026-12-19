# Issue #490 — issue

| | |
|---|---|
| Updated | 2026-12-19 |

## Where this stands

Delegated by `/codeo:triage` (run 2026-12-19.kbajpai.2, Q1; the engineer answered *file it*). Draft below awaits approval at the review gate. No question is open.

## Questions

None. The finding and its evidence came from the caller; the engineer's choice (*file it*) is the answer to whether it deserves an issue.

## Notes

Proposed: title "Close the documentation wording leftovers from #487 (F1-F9 and parked minors)"; no Issue Type (none defined); labels `documentation`, `priority: low` (rubric: low, polish/cleanup nobody waits on). agy not asked for.

## Outcome

Filed as #490 (https://github.com/kbajpai/codeo/issues/490), approved by the engineer at the review gate.

## Log

- 2026-12-19 — draft written
- 2026-12-19 — engineer's review applied: six pages not eight, F3 `⚠️` in `--markdown`, F6 version prefix; F9 kept as drafted

## Draft body

### Description

Six pages that #487 wrote or touched (`docs/installing.md`, `CONTRIBUTING.md`, `docs/setting-up.md`, `docs/release-checklist.md`, `docs/clock.md`, `.devcontainer/README.md`), one code comment (`scripts/clock.sh`) and one plan file say slightly more or less than the code does or repeat a host name that no page may carry. #487's QC rounds 1 and 2 recorded each as non-blocking and none was filed. This issue closes them, plus three cosmetic minors parked during implementation.

### Motivation / Context

#487 closed the documentation leftovers from #483; its own review found these in the text it added. None breaks anything. Two can mislead a reader: the overlay step that never says to push (F4) and the `--agy-only` clock sentence (F6). The rest are edge wording.

### Key Requirements

Each sentence below is made true of the code it describes, by changing the page (or the code comment), not the code. Locate each by its phrase; line numbers drift.

- **F1** `docs/installing.md`: "the helper files first and `codeo` last" — `install.sh` moves every file except `codeo` first (the man page and completions too).
- **F2** `docs/installing.md`: "prints these two lines" — when the old command was a symbolic link, `install.sh` prints a third line first.
- **F3** `CONTRIBUTING.md`: `unverified` is "printed as `ok`" — true of plain output only (`report()` in `scripts/doctor.sh` prints `ok` for `unverified`); `--markdown` renders the Status cell as `⚠️`, distinct from `ok` (`✅`).
- **F4** `docs/setting-up.md` step 5: has the reader hand-edit the `triage`, `cleanup` and `issue` overlays but never says to commit and push them to the base branch, which step 6 depends on.
- **F5** `docs/release-checklist.md` step 5: the `board` row sentence sits inside the "With `gate.mode` `github`" paragraph and reads as github-only, while `doctor` still runs it under `local`.
- **F6** `docs/clock.md` ("prints the line without the agy groups"): wrong under `--agy-only`, where `scripts/usage.sh` prints `nothing recorded since <since>`, prefixed by `codeo <version> · ` when the version can be stamped.
- **F7** `docs/release-checklist.md` step 5: "the only ruleset check" overstates; the step also runs `gh ruleset list`. "The only check that compares the live rulesets with `.github/rulesets/`" is exact.
- **F8** `docs/setting-up.md` step 5 and `.devcontainer/README.md` step 8: "by hand" is incomplete; the delete-and-run-`containers.sh` route given for `init.md` works for the other overlays too.
- **F9** `docs/plans/2026-12-18-close-documentation-leftovers-487.md`: names the Mac host inline in a constraint saying no page carries it. The name is already committed in `.codeo/config.json` (`gate.macHost`); remove it from the plan or record why it stays.
- **Parked minors** (from #487's `implement.md`): two long lines in `docs/release-checklist.md` step 5; the long `ssh` sentence in `CONTRIBUTING.md`; the `scripts/clock.sh` comment line that mixes the `--since` and `CODEO_CLOCK_NOW` sentences.

### Acceptance Criteria

- [ ] Each of F1-F8 is corrected so the sentence matches the code it describes, checked against `install.sh`, `scripts/doctor.sh`, `scripts/usage.sh` and the overlay steps.
- [ ] `docs/setting-up.md` step 5 says the edited overlays are committed and pushed to the base branch before step 6.
- [ ] F9 is resolved (name removed from the plan, or the plan says why it stays).
- [ ] The three parked minors are reflowed or reworded with no change in meaning.
- [ ] No script behaviour changes; `bash tests/run.sh` shows no new failure, and `tests/install.test.sh` `t_readme_install_blocks_match_the_script` still passes.
- [ ] A changelog fragment is added if the project's rule requires one for documentation.

### Out of Scope

- Any change to `install.sh`, `scripts/doctor.sh` or `scripts/usage.sh` behaviour.
- The two doctor behaviour gaps #487 promised to triage (`ruleset-claims` under `gate.mode: local`; the `plugin-pin` row on a direct run): filed separately.
- The older documentation issues #461 and #347.

<!-- codeo: how-to-start -->
### How to start this issue

Start only when the issue is Ready on the project board (or the project has no board). If it is not Ready, run `/codeo:triage` first and mark it Ready. Use whichever path fits your setup. Paths 1 to 5 need the container files that `/codeo:setup --containers` writes; path 6 needs only this checkout.

1. **From the home container, with the host service installed (usual path).** In `codeo shell home`, start `claude` and run `/codeo:init #<N>`. It cuts the branch, takes the lock and starts the issue's container on a host from the pool. Then run `codeo shell <N>` on the host, and `/codeo:plan` runs there.
2. **From the home container, without the host service.** Run `/codeo:init #<N>`. It prints the commands to run on the host. Run them there, then `codeo shell <N>`.
3. **One command from the host.** Run `codeo go <N>`. It needs no host clone and no host `claude` (the prerequisites are in the [Quick start](https://github.com/kbajpai/codeo/blob/main/docs/quickstart.md#1-prerequisites)): it runs in the home container (or in a host home checkout when CODEO_HOME_CLONE names one), starts the issue on a pool host when there is a pool, and prints the container, branch and host.
4. **Container only, when you already ran `/codeo:init`.** Run `codeo issue <N>`, then `codeo shell <N>`.
5. **In an sbx sandbox instead of a dev container.** Run `codeo issue <N> --sandbox`, then `codeo shell <N> --sandbox`. `codeo open <N>` opens the container or the sandbox in VS Code.
6. **A project with no role guard** (just set up with `/codeo:setup`). Run `/codeo:init #<N>` in this checkout. It switches to the issue's branch, takes the lock and hands off to `/codeo:plan` in the same session.

Then follow the workflow: `/codeo:plan`, `/codeo:implement`, `/codeo:qc`, `/codeo:close`. See the [Quick start](https://github.com/kbajpai/codeo/blob/main/docs/quickstart.md) and [Your first workflow](https://github.com/kbajpai/codeo/blob/main/docs/first-workflow.md).
<!-- /codeo: how-to-start -->

### Reference

- Surfaced in `.codeo/done/487/qc.md` (rounds 1-2, F1-F9) and `implement.md` Notes; #487 merged as #488.
- Found by `/codeo:triage`, run `2026-12-19.kbajpai.2`, Q1.
- 2026-12-19 — filed #490
