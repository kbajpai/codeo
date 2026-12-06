### Description

The #286 README pass and its QC left a list of statements in the docs, the man page and an overlay that no longer match the code. They were recorded in `.codeo/done/286/implement.md` and `qc.md` and never filed. Each one is a wrong or incomplete sentence, not a behaviour change.

- `docs/troubleshooting.md`: the sandbox name-check refusals (`.sbx/codeo-sandbox.sh:430-439`) are not documented.
- `docs/container-templates.md`: the placeholder table has no rows for `codeo-serve.sh` and `codeo-pool.sh`. `docs/installing.md` does not mention the shell completions.
- `.codeo/overlays/cleanup.md` (line 12) and its template seed say the owner slug comes from `CODEO_OWNER`, which the scripts no longer read.
- `.devcontainer/README.md:140` shows `building codeo-dev:codeo-home`, a bare name the code no longer builds. (#291 lists the same kind of fix at README:362.)
- `docs/setting-up.md` step 3 lists only part of what `codeo serve check` reports.
- The shipped man page (`templates/containers/.devcontainer/codeo`, near line 2884) lists `pool` among the commands that print `cannot tell who you are`.
- The `docs/troubleshooting.md` claim-refusal Fix line says to resume with `/codeo:init #<N>`, which in the same home checkout hits the same refusal.
- `docs/setting-up.md` and `docs/quickstart.md` carry "not verified on real machines yet" wording.
- `docs/release-checklist.md` and the #265 changelog fragment disagree on how many files are covered (nine and six), and the `CODEO_OWNER` wording in the #199 fragment is corrected by #194's. `changelog.d/` was consumed by the v1.1.0 release, so these two may already be moot.

### Motivation / Context

Found by `/codeo:triage` (run 2026-12-06.kbajpai.2, Q3) in the archived #286 dossiers. The list was written before v1.1.0 shipped, so some entries may already be fixed or have moved.

### Key Requirements

- Re-check each statement against the current code and docs first, and drop any that is already correct. Say which ones were dropped.
- Each remaining statement is corrected to match the code, with no issue numbers or "now" / "no longer" wording added to the docs.
- No behaviour changes: only docs, the man page, the overlay and its template seed.

### Acceptance Criteria
- [ ] Every item above is either corrected or reported as already correct.
- [ ] `grep -rn CODEO_OWNER .codeo/overlays templates/overlays` finds no statement that the scripts read it.
- [ ] `.devcontainer/README.md` shows no `codeo-dev:codeo-home` sample output.
- [ ] The man page's list of commands that print `cannot tell who you are` matches what the code does.
- [ ] The test suite passes, including any test that pins a corrected sentence.

### Out of Scope
- Any change to how the scripts behave.
- `codeo serve authorize` and the README's pool-host paragraph: a separate issue.
- The items #291 and #293 already cover.

### Reference
- `.codeo/done/286/implement.md` (Notes) and `.codeo/done/286/qc.md`
- Triage run `.codeo/intake/triage/2026-12-06.kbajpai.2.md`, Q3
- Related: #291, #290
