# Issue (new) — issue

| | |
|---|---|
| Issue | not filed yet |
| Branch | none (intake) |
| Updated | 2026-12-25 |

## Where this stands

Drafting. Reproduced on `main` 08abfd8 in the dev container, where `GIT_CONFIG_GLOBAL=/home/dev/.config/git/config`:
`bash tests/script-progress.test.sh` exits 1 with 7 `FAIL t_wiki_progress` lines; with the variable unset,
`all 6 cases passed`, exit 0. From triage 2026-12-25 Q2 (#606 `qc.md` F10). No issue found by search.

## Questions

### Q1 — Fix this one test, or make the whole suite independent of the caller's git settings?

**Why it matters:** another test that relies on `$HOME/.gitconfig` would break the same way.
**Options:** the suite's result does not depend on the caller's git configuration variables (recommended) · this test only.

**Answer:**
