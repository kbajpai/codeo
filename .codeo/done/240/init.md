# Issue #240 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/240 |
| Branch | `fix/240-close-medium-priority-qc-leftovers` |
| Owner | kbajpai |
| Updated | 2026-11-29 |

## Where this stands

Draft, waiting for the engineer's approval at the review gate. Branch `fix/240-close-medium-priority-qc-leftovers` will be cut off `main` at `704063a4586f7e493ca90cadfc21aa7fe5d8cb57` in a scratch worktree, pushed create-only as the claim, and the issue assigned to `kbajpai` and moved Ready → In progress. Nothing is on origin yet.

## Questions

None.

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/240 — Close the medium-priority QC leftovers: #190, #192, #207, #217, #198, #220 and #233 (consolidates #205, #226, #238) |
| State | open · labels `bug`, `priority: medium` |
| Branch | `fix/240-close-medium-priority-qc-leftovers` off `main` at `704063a4586f7e493ca90cadfc21aa7fe5d8cb57` |
| Board | Ready → In progress |

**Problem.** Three QC-leftover issues (#205, #226, #238) were consolidated into this one: the non-blocking findings left on #190, #192, #207, #217, #198, #220 and #233. They include real defects: two reproduced home-checkout guard bypasses (`git commit --am`, a quoted `-C`/`cd` target), a release-checklist step that misleads the next releaser about `## Unreleased`, and a triage run file that a second machine can overwrite with a stale `_Pending` copy. The rest is wizard, test-isolation and test-strength gaps and help/doc wording that says more than the code does. Each finding is fixed or recorded as accepted in one pull request, defects first.

**Acceptance criteria** — verbatim from the issue, unchecked:
**From #205**
- [ ] `git commit --am -m x` in a home clone with only `.codeo/` staged is refused, with a test.
- [ ] A quoted `-C` or `cd` target with a space in the home path is refused from an issue checkout, or appears in the page's not-seen list, with a test.
- [ ] A rename into `.codeo/` that removes a tracked source file is refused, with a test.
- [ ] Every command F18 names is refused or on the page's list.
- [ ] A rerun of the wizard on a repository whose name gives no codename succeeds using the kept config's codename.
- [ ] After a codename change, doctor or the docs say the seeds must be re-seeded.
- [ ] `perl` is on the requirements list, or `scripts/containers.sh` renders without it.
- [ ] With an invalid kept `codename`, a non-object `repo`, or `baseBranch: TODO-set-me`, the wizard and `setup.sh --containers` refuse before writing the pin or codename.
- [ ] `containers.sh --force` leaves a symlink's target untouched.
- [ ] Each wording slip listed above is corrected, or the issue says why it was dropped.
- [ ] The full suite passes.
**From #226**
- [ ] `docs/release-checklist.md` step 6 no longer offers to "remove the heading", and a test or a reproduction shows `assemble` with a leftover `## Unreleased` either refusing or the sentence leading the releaser to a correct result.
- [ ] A fragment mix of `yes, with one step: …` and `no — …` keeps the adopter step in the assembled line, or is refused; a test covers it.
- [ ] `Config schema:` and `none (…)` handling are covered by tests for the cases named above, and `assemble` rejects a bad version or date shape.
- [ ] `README.md`, `docs/skills.md` and `CONTRIBUTING.md` state what the moved-base check, the pin and the init lease read do, with no sentence claiming more than the code.
- [ ] `codeo update` prints a version line that is true when files changed and the constant did not; a test covers it.
- [ ] Every #217 documentation statement listed above matches the code, and `go` makes no board write before its `jq` and `claude` checks.
- [ ] Each finding listed above is fixed or recorded as accepted in the pull request description.
- [ ] `bash tests/readme.test.sh` and `bash tests/run.sh` pass.
**From #238**
- [ ] A finished triage run on origin is not replaced by a stale local `_Pending` copy from a second machine; a test builds that case and fails on the base commit.
- [ ] The two naming tests in F9 fail when run against the old whole-directory commit.
- [ ] Each finding listed above is fixed or recorded as accepted in the pull request description.
- [ ] The README, `docs/`, help and man page lines named above match what the code prints, each read against the code.
- [ ] `bash tests/run.sh` ends `all cases passed`, and the touched tests pass 20 of 20 runs under load.
- [ ] Every finding above is fixed or recorded as accepted in the pull request description.

**Out of scope.**
- Anything the source issues listed as out of scope, and the designed multi-engineer work under #194 (#196, #197, #199, #200, #201).
- From #205: #190's promised design work (one `codeo` command per machine, a project's toolchain in the sbx sandbox, `sort -V` before macOS 13, private repositories, a per-project command name, pinning the rendering plugin's version); whether `git clean -fdx` and `git branch -f` belong in the guard; F14 (`flock` missing on stock macOS).
- From #226: #207's F15 (decided in plan Q11); the findings already filed as #219 and #220; splitting `codeo go`'s result recording into a new feature.
- From #238: new `intake.sh` features, per-machine run ownership beyond F8, changing the "local first" rule for unsaved answers; the #219, #226, #232 leftovers and container ownership (#199).

**Open at intake.** Whether `git clean -fdx` and `git branch -f` belong in the home-checkout guard (#205, round 1 F5 and round 2 F13): the engineer decides, and it is out of scope until then. The issue records nothing else unresolved. Overlap to plan for: #234 (v1.0.13 release, In review) shares `README.md`, the changelog, `install.sh` and `.devcontainer/codeo` with this work; cut now off `main` at `704063a4586f7e493ca90cadfc21aa7fe5d8cb57`, `/codeo:plan`'s footprint check will compare.

## Log

- 2026-11-29 — draft written, awaiting the review gate
