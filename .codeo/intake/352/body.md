### Description

Non-blocking findings from the wiki publish step (#322) and the agy roles (#326) that no issue covers. One of them can publish a broken wiki link; the rest are wrong wording or rare refusals.

**Wiki (`scripts/wiki.sh`, `docs/`)**
- `check` skips the link test when either side of `[[label|Target]]` is an image or URL, so a `/` in the label (`[[See a/b|Missing]]`) skips it and a broken link can be published. `docs/wiki.md:90` says only a target containing `/` is skipped.
- `prose` in `check` (~393-404) refuses valid code with exit 14: a 4-backtick fence holding a 3-backtick line, and an inline code span that wraps across a line.
- Files inside an untracked nested git repository are hashed with its `.git` (~984-994), so `git status` or `git fetch` there during a run gives exit 22 with no edit.
- `docs/wiki.md:72-73` says every file the global config includes is watched, but an `includeIf` whose condition is false is not; the comment at ~1033 says git reads no relative `core.excludesFile`, though it resolves one from the work tree root.
- `docs/troubleshooting.md:232`: the heading "The wiki step says the wiki has no repository." has no blank line before it, so it renders glued to the previous bullet.

**Agy roles**
- `scripts/spec-tests.sh:16`: the header says no part may start with `-` and none may begin with `.git/` or `.codeo/`; the code refuses a leading `-` only on the whole path, and refuses those parts at any depth.
- `docs/configuration.md` (the `review.agy.mapRepos` row) and `docs/review-engine.md` ("The map.") read as if only a relative entry is dropped; the whole map is not run.
- `skills/init/SKILL.md` step 10a does not say what to do when the push of its dossier commit fails, which leaves step 11 to take the lock over an unpushed commit.
- `scripts/lock.sh` `find_issue` escapes `/`, which GNU grep 3.8 and later warns about on a stderr the script discards.

### Motivation / Context

The broken-link case defeats the check the engineer relies on before a wiki publish. The rest are statements that say more than the code does, or an unwritten failure path in a skill.

### Key Requirements

- `check` tests the link target on the right of `|`, and tests the left side only when the right is empty or starts with `alt=`.
- The wiki docs, the `spec-tests.sh` header, the `mapRepos` rows and the troubleshooting entry say what the code does.
- `skills/init/SKILL.md` step 10a names what happens when the dossier push fails.
- `find_issue` runs without a grep warning.
- The rare refusals (4-backtick fence, wrapped code span, nested repository) are fixed, or each is written down as a limit in `docs/wiki.md`.

### Acceptance Criteria

- [ ] `wiki.sh check` fails on `[[See a/b|Missing]]` when `Missing` is not a page, with a test.
- [ ] A 4-backtick fence containing a 3-backtick line, and an inline code span wrapped across a line, pass `check`, or `docs/wiki.md` names them as limits.
- [ ] The nested-repository, `includeIf` and `core.excludesFile` statements in `docs/wiki.md` and `wiki.sh` match the behaviour.
- [ ] `docs/troubleshooting.md` renders the heading as its own entry.
- [ ] The `spec-tests.sh` header, the `mapRepos` docs and `skills/init/SKILL.md` step 10a match the code, and `lock.sh find_issue` prints no grep warning on GNU grep 3.8+.
- [ ] `bash tests/run.sh` passes.

### Out of Scope

- Generating wiki pages, or changing which places the detector watches.
- The `review.agy.mapRepos` design.

### Reference

- `.codeo/done/322/qc.md` round 10: N10-N13, F7.
- `.codeo/done/326/qc.md` round 4: F21, F22.
- Same shape as #345 and #347.
