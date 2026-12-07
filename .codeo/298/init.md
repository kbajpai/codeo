# Issue #298 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/298 |
| Branch | `docs/298-correct-stale-doc-statements-left` |
| Owner | kbajpai |
| Updated | 2026-12-07 |

## Where this stands

Branch `docs/298-correct-stale-doc-statements-left` cut off `main` at `472c62ddded64d714625ac643033320075f09099`, claimed and pushed. Nothing is open; the next step is `/codeo:plan`, run in this issue's own container.

## Questions

None.

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/298 — Correct the stale doc statements left after the #286 README pass |
| State | open · labels `documentation`, `priority: low` |
| Branch | `docs/298-correct-stale-doc-statements-left` off `main` at `472c62d` |
| Board | Ready → In progress |

**Problem.** The #286 README pass and its QC left a list of statements in the docs, the man page and an overlay that no longer match the code (sandbox name-check refusals, missing placeholder rows and completions, `CODEO_OWNER` wording, a `codeo-dev:codeo-home` sample, `codeo serve check` coverage, the man page's `cannot tell who you are` list, a claim-refusal Fix line, "not verified on real machines yet" wording, and two changelog/checklist disagreements that may be moot). Some entries may already be fixed. Each is to be re-checked against the current code, then corrected or reported as already correct. Docs, man page, overlay and its seed only; no behaviour change.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] Every item above is either corrected or reported as already correct.
- [ ] `grep -rn CODEO_OWNER .codeo/overlays templates/overlays` finds no statement that the scripts read it.
- [ ] `.devcontainer/README.md` shows no `codeo-dev:codeo-home` sample output.
- [ ] The man page's list of commands that print `cannot tell who you are` matches what the code does.
- [ ] The test suite passes, including any test that pins a corrected sentence.

**Out of scope.** Any change to how the scripts behave. `codeo serve authorize` and the README's pool-host paragraph (#299). The items #291 and #293 already cover.

**Open at intake.** Nothing. Note for `/codeo:plan`: #301 (in flight) also edits `docs/setting-up.md`, the man page and `.devcontainer/README.md`, in different sections.

**Adopted.** `.codeo/298/issue.md`, from `codeo/intake`.

## Log

- 2026-12-07 — initialized: branch docs/298-correct-stale-doc-statements-left off main at 472c62d · cost: codeo 1.1.0 · 1m · sonnet-5-5 29k in + 856k cached / 3k out
