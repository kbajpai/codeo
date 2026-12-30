# Issue #718 — init

| | |
|---|---|
| Issue | [#718](https://github.com/kbajpai/codeo/issues/718) |
| Branch | `fix/718-fix-gate-shellcheck-suite-no` |
| Owner | `kbajpai` |
| Base | `main` at `036be76f205ee57bd869c699184c88ebe6b6abbb` |
| Updated | 2026-12-29 |

## Where this stands

Branch `fix/718-fix-gate-shellcheck-suite-no` cut off `main` at `036be76f205ee57bd869c699184c88ebe6b6abbb` and pushed; workflow lock taken. Handing off to `/codeo:plan`.

## Questions

None.

## Outcome

Restore pinned `shellcheck` version enforcement in this repository's local gate `shellcheck` container suite so it verifies the container's installed `shellcheck` matches `tools/shellcheck.sh --pin` (`0.11.0`) or fails with a message naming both versions, cover it with a test that fails on current `main`, update `CONTRIBUTING.md`'s pin paragraph to match, and verify all three Linux container suites pass on both x86_64 and aarch64.

**Acceptance criteria (verbatim from #718):**

- [ ] The gate's `shellcheck` suite runs the version `tools/shellcheck.sh --pin` prints, or fails with a message naming both versions.
- [ ] A test covers it and fails on today's files.
- [ ] `CONTRIBUTING.md`'s paragraph on the pin matches the behaviour.
- [ ] The three Linux suites still pass on x86_64 and aarch64.

**Out of scope:** Changing the pinned version; the shipped container templates for other projects.

**Unresolved questions:** None.

**Board:** `Ready` → `In progress` on `#3 Codeo`.

## Log

- 2026-12-29 — initialized: branch fix/718-fix-gate-shellcheck-suite-no off main at 036be76f205ee57bd869c699184c88ebe6b6abbb · cost: unavailable · time: unavailable
