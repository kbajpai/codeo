# Issue #226 — issue

## Questions

### Q1 — One issue or three?

**Answer:** one, consolidated (engineer: "Try consolidate issues"), as #219 did.

## Draft

Title: Close the #207 and #217 QC leftovers: changelog tool and release checklist, close/init/inventory pin, and codeo go/done/update
Type: none (no Issue Types). Labels: none. Priority: medium (a workaround exists; F18 only misleads the next releaser).

### Description

Close the non-blocking findings that `/codeo:qc` and `/codeo:implement` left on #207 and #217 and that no issue carries. Each is a wording, comment, test or small script gap; nothing here breaks a run today, except that F18 gives the next releaser a misleading instruction. They are fixed or ruled out in one pull request, as #185, #193, #205 and #219 do for earlier workflows.

### Motivation / Context

`/codeo:triage` collected them on 2026-11-28 (run 5, Q1-Q3), and the engineer chose to file them together as one issue. They sit in archived dossiers under `.codeo/done/207/` and `.codeo/done/217/` on `main`. F18 matters for #224 (v1.0.12), the first release after the changelog fragments of #207: `main` carries a `## Unreleased` section now, and the checklist sentence that explains what to do with it is wrong.

### Key Requirements

From #207, changelog tool and release docs (`.codeo/done/207/qc.md` F10, F11, F13, F14, F18 and the carried minors):
- `docs/release-checklist.md` step 6 stops saying "fold or remove the heading or the existing section first". Removing only the `## Unreleased` heading makes `assemble` succeed and leaves entries under `# Changelog` outside any release. The sentence says to fold `## Unreleased` into a fragment (`changelog.d/<N>.md` with its header lines). Optionally `assemble` refuses any non-blank line between `# Changelog` and the first `## ` heading.
- A `yes, with one step: …` safe-to-bump note is no longer dropped when another fragment says `no — …`: the notes are appended to the caution, or the mix is refused (F13).
- A `none (…)` shared-state value no longer leads an assembled line that lists real changes (F14).
- `Config schema:` is taken from the previous section, or refused when no fragment says it, rather than defaulting to `1 (unchanged)`; a value like `1 → 2` does not default to it (F10 and a carried minor).
- Blank lines after a fragment's header no longer leak into its body, and `assemble` checks the shape of the version and date (F11).
- CRLF fragments no longer keep `\r`; an existing version section is refused; the `yes` dedupe is case-insensitive; a stripped caution reason does not keep stray punctuation; two non-`no` cautions joined are covered by a test; `tests/intake-lease.test.sh:106` no longer reads the repository's own `resources`.

From #207, `close`, `init` and the inventory pin (`.codeo/done/207/qc.md` F12, F16, F17, F19, F20, F21 and the carried minors):
- `README.md` and `docs/skills.md` say the moved-base check runs "on every pass"; it runs on every pass of `/codeo:close`'s waiting phase only (F12). The wording is fixed, or the check also runs in step 3.
- `skills/init/SKILL.md` step 3 (a failed `lease list` read is reported and the step carries on) and rule `init-12` (a failed script still stops the skill) no longer read against each other in a headless run (F20).
- The `holds` and `waits for` lines `init` prints reach the engineer and `init.md` when it runs under `codeo go`, or the gap is recorded as accepted (F21).
- `CONTRIBUTING.md` and `changelog.d/207.md` stop saying two changes to different rules "merge without a conflict" where the fixture can conflict alone; `tests/inventory-pin.test.sh` covers adding a skill's last rule next to a reworded neighbour (F19).
- The docs say that any shared path counts as moved, so a pull request that merges first can send a later one back through a round (F17); a `Graded base:` line in a form the reader does not match is named in the docs (F16).
- `scripts/base-moved.sh` and `close` step 9 describe the merge-base start; `close` step 9 exit 1 names a remedy for a shallow clone; `tests/base-moved.test.sh` has a case for the *Update branch* state.

From #217, `codeo go`, `codeo done` and `codeo update` (`.codeo/done/217/qc.md` F13-F20 and the parked list):
- `codeo update` no longer prints "already the newest" when the downloaded files changed but `CODEO_VERSION` did not; the wording does not claim it and says the files changed (F13), in `.devcontainer/codeo` and its template.
- The inexact statements in `.devcontainer/README.md` and `README.md` are corrected: the `done`-after-manual-removal message, `go` "downloads none of the scripts", both commands "need `claude`", the diagram's missing board-not-configured branch, and the retry message's "the card is In progress" (F14, F15).
- `go` checks `jq` and `claude` before it writes the board (F16); the keychain test reaches `security` (F17); the recorded `--approved` note is worded to be true when `--approved` was typed by hand (F18); the wording nits F19 and F20 are fixed.
- The parked branches are tested or recorded as accepted: board-set failure, missing `jq`, a custom Backlog name; the headless call's missing timeout stays documented.

### Acceptance Criteria
- [ ] `docs/release-checklist.md` step 6 no longer offers to "remove the heading", and a test or a reproduction shows `assemble` with a leftover `## Unreleased` either refusing or the sentence leading the releaser to a correct result.
- [ ] A fragment mix of `yes, with one step: …` and `no — …` keeps the adopter step in the assembled line, or is refused; a test covers it.
- [ ] `Config schema:` and `none (…)` handling are covered by tests for the cases named above, and `assemble` rejects a bad version or date shape.
- [ ] `README.md`, `docs/skills.md` and `CONTRIBUTING.md` state what the moved-base check, the pin and the init lease read do, with no sentence claiming more than the code.
- [ ] `codeo update` prints a version line that is true when files changed and the constant did not; a test covers it.
- [ ] Every #217 documentation statement listed above matches the code, and `go` makes no board write before its `jq` and `claude` checks.
- [ ] Each finding listed above is fixed or recorded as accepted in the pull request description.
- [ ] `bash tests/readme.test.sh` and `bash tests/run.sh` pass.

### Out of Scope
- #207's F15: a decision already taken (plan Q11).
- The findings already filed as #219 (#204, #206, #195, #181, #213) and #220 (CI flakes).
- Splitting `codeo go`'s result recording into a new feature beyond what F21 names.

### Reference
`.codeo/intake/triage/2026-11-28-5.md` Q1-Q3; `.codeo/done/207/qc.md` rounds 2-4; `.codeo/done/217/qc.md` rounds 1-3 on `main`. Siblings: #185, #193, #205, #219. Related: #224 (the release that meets F18).

## Outcome

Approved and filed as #226 (priority: medium).

## Log

- 2026-11-28 — drafted · cost: unavailable
