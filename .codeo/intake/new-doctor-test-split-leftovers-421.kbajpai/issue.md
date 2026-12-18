# Issue — issue (draft)

| | |
|---|---|
| Updated | 2026-12-18 |

## Where this stands

Drafted at the review gate; awaiting the engineer's approval. The finding set, scope and dismissals (F5, F6) were fixed by the engineer in `/codeo:triage` run `2026-12-18.kbajpai.2` Q1, so no scoping questions are open.

## Questions

None.

## Notes

- Proposed: title "Close the case-guard and stale-comment leftovers from #421 (doctor-cases defined_names, plugin-allow and rulesets comments)"; labels `bug`, `priority: low` (rubric: a follow-up nobody is waiting on); no Issue Type (`issue-types` printed nothing).
- F2's fix (narrow the sentence or extend the guard) is left to `/codeo:plan`.

## Draft body

### Description

Four non-blocking findings from #421's QC round 1 (the doctor and intake-lease test split, merged as #474) were recorded as promised work and never filed. One is a gap in the new case-listing guard; three are comments and a sentence that now name the wrong file. Each was re-checked against `origin/main`.

- **F1.** `tests/doctor-cases.test.sh` (`defined_names`, line 30) matches only `name() …`. A new case written `name(){` or `function name {` and never added to a part's `cases` array passes the guard and never runs (QC showed this by mutation on a copy). Every definition today uses `name() {`.
- **F2.** `CONTRIBUTING.md` (tests section, line 57) says the doctor guard fails a function "that two parts list". `every_case_is_listed_once` compares only the `cases` arrays, so a helper listed in two parts' `helpers=( … )` passes.
- **F3.** `tests/plugin-allow.tsv:3` says `tests/devcontainer.test.sh` and `tests/doctor.test.sh` both run every row. The verdicts case now lives in `tests/doctor-3.test.sh`.
- **F4.** `tests/rulesets.test.sh:192-193` says `tests/doctor.test.sh`'s stub builds its rulesets from environment variables. That stub is now in `tests/fixtures/doctor-lib.sh`.

### Motivation / Context

#421 split `doctor` and `intake-lease` into parts so no test file takes more than about 90 s. The guard in `tests/doctor-cases.test.sh` is what keeps a case from being dropped by the split; F1 is a way for it to miss one. F2 to F4 are stale statements the split left behind in files outside its footprint.

### Key Requirements

- A case defined with any ordinary function syntax in a doctor part (`name() {`, `name(){`, `function name {`, `function name() {`) and absent from every `cases` array fails the guard.
- `CONTRIBUTING.md`'s description of the guard says only what the guard checks, or the guard is extended so the sentence is true (for a helper listed in two parts). Which of the two is a choice for `/codeo:plan`.
- The comments in `tests/plugin-allow.tsv` and `tests/rulesets.test.sh` name the file that actually holds the case or stub.
- No case is dropped or renamed; the per-file wall-clock targets #421 set still hold.

### Acceptance Criteria

- [ ] A mutation test shows an unlisted case written as `name(){` and as `function name {` makes `tests/doctor-cases.test.sh` fail, and the same cases listed pass.
- [ ] `CONTRIBUTING.md`'s guard sentence matches what `tests/doctor-cases.test.sh` and `tests/intake-lease-cases.test.sh` check; a helper listed in two parts either fails the guard or the sentence no longer claims it does.
- [ ] `tests/plugin-allow.tsv:3` names `tests/doctor-3.test.sh` (with `tests/devcontainer.test.sh`) as the files that run every row.
- [ ] `tests/rulesets.test.sh`'s comment names `tests/fixtures/doctor-lib.sh` as the home of the stub.
- [ ] `bash tests/run.sh` passes.

### Out of Scope

- #421's F5 (the changelog fragment's "finishes sooner" wording) and F6 (`doctor-3`'s 8 s margin under the 90 s target): the engineer dismissed both. F6 is revisited only if CI shows `doctor-3` above the target.
- Any further split of the test files.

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

- `.codeo/done/421/qc.md` on `origin/main`, round 1, findings F1-F4 (and `implement.md`'s deferred minors).
- Pull request #474 (the split).
- #473 is sequenced beside #421 on `tests/doctor.test.sh`; check for overlap when this is planned.
- Surfaced by `/codeo:triage`, run `2026-12-18.kbajpai.2`, Q1.
