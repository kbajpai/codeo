# Issue #495 — issue

| | |
|---|---|
| Updated | 2026-12-19 |

## Where this stands

Delegated by `/codeo:triage` (run 2026-12-19.kbajpai.3, Q3; engineer answered *file it*, as a new issue distinct from #491). Draft below awaits approval at the review gate. No question is open.

## Questions

None.

## Notes

Proposed: title "Stop doctor skipping the base-branch ruleset checks when one person is local over a github default"; no Issue Type; labels `bug`, `priority: medium` (rubric: medium, limited effect; a person can still run `tools/rulesets.sh check`). Checked in scripts/doctor.sh that the ruleset skip follows the effective user mode. The committed mode in this repo is `local`, so the effect is on github-default projects; stated in the draft. agy not asked for.

## Outcome

Filed as #495, approved by the engineer at the review gate.

## Log

- 2026-12-19 — draft written

## Draft body

### Description

`scripts/doctor.sh` decides whether to read the repository's rulesets from the **effective** gate mode: a person's own setting (`codeo gate config get mode`), else the committed `gate.mode`. When that effective mode is `local`, it prints `ruleset` and the six `ruleset-*` rows as `ok … not checked, gate.mode is local` and reads no ruleset. Before #489 (merged as #492) the mode was the same for everyone, so "local means no ruleset on the base branch" was true of the repository. Now one person can be `local` over a repository whose committed default is `github`; the rulesets still exist and protect everyone else, but that person's `doctor` stops looking at them. The two docs sentences that explain the skip have the same over-reach: `docs/gate.md` and `docs/configuration.md` say that with an effective `local` mode nothing server-side protects the base branch.

### Motivation / Context

#489's plan (Q4) chose to keep today's behaviour per effective mode and to file the over-wide skip as a follow-up; its QC round 1 (F3) recorded the docs sentences as inaccurate. The practical effect is that a gatekeeper who opts into `local` no longer hears about a broken, missing or bypassable ruleset on a repository that otherwise relies on one, and the docs tell them none exists.

This repository's committed default is `local` today, so the effect shows where the committed default is `github`: other projects, and this one if its default moves to `github` later.

Relation to #491: that issue covers the `ruleset-claims` row under `local` only and says the six base-branch rows stay `not checked`. This issue is about those six rows and the docs sentences; the two should be planned together or one after the other, so they do not edit the same branch of `doctor.sh` independently.

### Key Requirements

- `doctor` distinguishes "this repository's rulesets are not expected" (the committed mode is `local`) from "this person is local, the repository is not". In the second case the ruleset rows are judged as under `github`, or are shown as informational with the reason named, not as "not checked, gate.mode is local".
- A user layer that cannot be read keeps falling back to the committed mode, as today.
- The docs sentences in `docs/gate.md` and `docs/configuration.md` say what is true: the rulesets exist or not according to the repository's setting, not the person's.
- Behaviour with the committed `gate.mode` `local` is unchanged: the six rows stay `not checked`.

### Acceptance Criteria

- [ ] With the committed `gate.mode` `github` and a user layer of `local`, `doctor` judges the base-branch ruleset rows (or marks them informational with a reason that names the committed mode), and a missing or weakened base-branch ruleset is reported.
- [ ] With the committed `gate.mode` `local`, the six `ruleset-*` rows are unchanged (`not checked`).
- [ ] With an unusable user file, the ruleset rows still follow the committed mode.
- [ ] `docs/gate.md` and `docs/configuration.md` no longer say that an effective `local` mode means nothing server-side protects the base branch.
- [ ] Each case above has a test in the doctor test files.
- [ ] `bash tests/run.sh` shows no new failure beyond the known container-only `review.test.sh` case.

### Out of Scope

- The `ruleset-claims` check under `local` (#491), and the `plugin-pin` gap in it.
- Moving this repository's committed `gate.mode` to `github`.
- Any change to how the gate itself merges in either mode.
- The behaviour defects (#493) and wording leftovers (#494) from the same dossier.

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

- Surfaced in `.codeo/done/489/plan.md` (Q4, "Follow-ups promised, not filed here") and `.codeo/done/489/qc.md` round 1 (F3); #489 merged as #492.
- Code: `scripts/doctor.sh` (effective-mode read near the top; the ruleset rows' `gate_mode == local` branch and the comment "gate.mode local keeps no ruleset on the base branch"); docs: `docs/gate.md`, `docs/configuration.md`.
- Found by `/codeo:triage`, run `2026-12-19.kbajpai.3`, Q3.
- 2026-12-19 — filed #495
