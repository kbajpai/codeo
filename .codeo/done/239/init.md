# Issue #239 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/239 |
| Branch | `docs/239-close-low-priority-qc-leftovers` |
| Owner | kbajpai |
| Updated | 2026-11-29 |

## Where this stands

Initialized. Branch `docs/239-close-low-priority-qc-leftovers` was cut off `main` at `704063a4586f7e493ca90cadfc21aa7fe5d8cb57` and pushed create-only; #239 is assigned to `kbajpai` and its card moved Ready → In progress. Next: `/codeo:plan` in the issue's container.

## Questions

None.

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/239 — Close the low-priority QC leftovers: #173, #176, #170, #204, #206, #195, #181, #213, #193, #224 and #227 (consolidates #185, #219, #232) |
| State | open · labels `documentation`, `priority: low` |
| Branch | `docs/239-close-low-priority-qc-leftovers` off `main` at `704063a4586f7e493ca90cadfc21aa7fe5d8cb57` |
| Board | Ready → In progress |

**Problem.** Three cleanup issues (#185, #219, #232) were consolidated into this one: the low-priority, non-blocking findings that `/codeo:qc` and `/codeo:implement` left on #173, #176, #170, #204, #206, #195, #181, #213, #193, #224 and #227. Each is a small wording, comment, test-guard or script gap in READMEs, docs, hooks, tests and `/codeo:meta`; none breaks a run, though a few statements are untrue (for example the WSL2 LAN caveat and `README.md:173`). They are fixed or recorded as accepted in one pull request.

**Acceptance criteria** — verbatim from the issue, unchecked:
**From #185**
- [ ] Each requirement above is fixed, or the pull request names it as dismissed with a reason.
- [ ] `.claude/hooks/session-start.sh` and `installed_entry` in `install.sh` agree on a case with two `superpowers@*` entries, the first disabled, or the comment states the difference; a test pins whichever is chosen.
- [ ] `docs/release-checklist.md` step 6 names every release-version stub and example in `tests/install.test.sh` and `docs/updating.md`, with none in a group that contradicts the test.
- [ ] `docs/home-checkout.md` says the `codeo` command, not `install.sh`, needs `flock`.
- [ ] `open_on_macos_without_code_is_one_line` runs its check on a host that has `code` on a standard path, and `a_failing_uname_is_not_macos` asserts the exit code.
- [ ] `bash tests/run.sh` ends `all cases passed`.
**From #219**
- [ ] `inflight.sh` and its header comment name the archive-to-`pr create` window, and a test covers it.
- [ ] `scripts/cleanup.sh` refuses `{issue-number}` and `{a.b}` tokens and accepts `{a,b}` and `{{.Names}}`; the dossier and intake comment state the real reason a rebuilt push is safe; the removal-record delete is documented.
- [ ] A stale `refs/codeo/verify/*` ref produces its own message, not "cannot reach origin".
- [ ] The #195 test and doc gaps listed above are covered or recorded as accepted.
- [ ] The README, changelog and header text for #181 matches `session-title.sh`, and `seq_file` no longer needs git 2.31.
- [ ] Every #213 README and changelog item above is corrected under `## Unreleased`, and `bash tests/readme.test.sh` passes.
- [ ] `bash tests/run.sh` passes.
**From #232**
- [ ] `README.md:173`, `:562`, `:27` and `:542-544`, `.devcontainer/README.md:106` and the WSL2 sentence match what the code prints, each read against the code.
- [ ] Each finding listed above is fixed or recorded as accepted in the pull request description.
- [ ] `/codeo:meta`'s advice for a container with no record says where to run `devcontainer-start.sh`; a test covers it.
- [ ] `hits.awk`'s header states what it cannot detect, or a test covers each form named in F3.
- [ ] `bash tests/readme.test.sh` and `bash tests/run.sh` pass.
- [ ] Every finding above is fixed or recorded as accepted in the pull request description.

**Out of scope.**
- Anything the source issues listed as out of scope (below), and the designed multi-engineer work under #194 (#196, #197, #199, #200, #201).
From #185:
- The #177 and #179 findings, and the release #182.
- The `readlink -f` in `codeo update`: QC noted it as pre-existing and it works on macOS 12.3 or later, so it is not a defect here.
- Any new behaviour beyond what the findings name; F13 and F16 are optional and may be dismissed.
From #219:
- #181's F1: the review's own finding that `source` is `"fork"` for forks, so nothing is wrong.
- #188's `jq` fallback: dismissed in the triage run.
- CI flakes and `tests/sandbox.test.sh`, filed separately.
From #232:
- Container ownership and naming (#199), the #207 and #217 leftovers (#226), the #204, #206, #195, #181 and #213 leftovers (#219), CI flakes (#220).
- New `/codeo:meta` facts or new host probes.

**Open at intake.** The issue leaves nothing unresolved. Overlap to plan for: #240 (the medium-priority batch) is In progress on `fix/240-close-medium-priority-qc-leftovers` and edits docs, READMEs and tests of the same kind; `/codeo:plan`'s footprint check will compare once both have plans.

## Log

- 2026-11-29 — initialized: branch docs/239-close-low-priority-qc-leftovers off main at 704063a4586f7e493ca90cadfc21aa7fe5d8cb57 · cost: unavailable
