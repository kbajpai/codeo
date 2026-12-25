# Issue #607 — issue

## Outcome

Filed as #607 (https://github.com/kbajpai/codeo/issues/607).

- **Title:** Remove wiki refresh from `/codeo:close` and replace `/codeo:wiki` with an independent `/codeo:docs` skill (docs, wiki, and man pages)
- **Issue Type:** none (user-owned repository)
- **Labels:** `enhancement`, `documentation`
- **Priority:** `priority: medium` — worth doing; there is a workaround, or the effect is limited, and the default when neither `blocker`, `high` nor `low` fits (`/codeo:wiki` can already be run standalone and `/codeo:close`'s wiki offer can be declined).

## Draft Body

### Description

Decouple wiki refreshes from `/codeo:close` and replace `/codeo:wiki` (`skills/wiki/SKILL.md`) with a standalone `/codeo:docs` skill (`skills/docs/SKILL.md`) that keeps a project's Markdown documentation, man pages (when present), and GitHub Wiki (when enabled) in sync with the codebase.

### Motivation / Context

Today, wiki refreshes are coupled into `/codeo:close` (step 13a in `skills/close/SKILL.md`), which pauses closing a merged PR for several minutes while holding workflow leases and the lock. Meanwhile, `/codeo:wiki` only regenerates the GitHub Wiki from existing `docs/` — there is no unified, independent skill for auditing and refreshing a project's Markdown docs, man pages, and GitHub Wiki together or selectively.

### Key Requirements

1. **Remove wiki refresh from `/codeo:close`:**
   - Remove step `13a` ("Offer a wiki refresh") and all wiki-specific preamble, cleanup, hand-off, and retry-suffix clauses from `skills/close/SKILL.md`.
   - `/codeo:close` never invokes `scripts/wiki.sh` or prompts to refresh the wiki; it focuses strictly on PR opening, merge proof, branch/lease/lock cleanup, and handing off to `/codeo:triage`.
   - Update `tests/close-skill.test.sh` to match.

2. **Replace `/codeo:wiki` with `/codeo:docs` and expand its scope:**
   - Replace `skills/wiki/SKILL.md` with `skills/docs/SKILL.md` (invoked independently as `/codeo:docs`, optionally supporting targeted scopes such as `docs`, `wiki`, `man`, or all three by default — exact invocation syntax to be decided in `/codeo:plan`).
   - Support auditing and refreshing three documentation surfaces:
     1. **Docs (`docs/`, `README.md`, etc.):** audit user and reference docs against current code, flag drift, and draft updates for engineer review.
     2. **Man pages:** when the repository ships man pages (e.g., `templates/containers/.devcontainer/codeo.1` + `codeo` help texts + `tools/man-embed.sh` / `scripts/containers.sh`), audit and refresh them to stay in sync with the CLI; skip cleanly when a project has no man pages.
     3. **GitHub Wiki:** when `wiki.publish` is `true`, generate/update wiki pages from current `docs/` using `scripts/wiki.sh`, show the full diff, and push to the wiki repository only after explicit engineer confirmation (preserving existing `wiki-02` / `wiki-03` confirmation and scratch-fingerprint safety rules).
   - **Repository write safety:** Unlike the old wiki-only skill (which never modified the main repository and ran from the home checkout on `main`), refreshing `docs/` and man pages edits tracked repository files. `/codeo:docs` must never commit directly to the base branch (`main`) or bypass branch rulesets.

3. **Update role guards, overlays, config compatibility, docs, and tests:**
   - Update `.devcontainer/scripts/role.sh`, `.codeo/overlays/` and `templates/containers/.codeo/overlays/` (`wiki.md` → `docs.md`, re-stamped via `scripts/containers.sh`), `lib/env.sh`, `scripts/doctor.sh` (where referencing `/codeo:wiki`), and skill inventories/docs (`README.md`, `docs/skills.md`, `docs/skills-inventory.md`, `docs/extension-points.md`, `docs/home-checkout.md`, `docs/handoff.md`, `docs/wiki.md`, `docs/configuration.md`, `docs/troubleshooting.md`).
   - Decide config-key compatibility (`wiki.publish`, `review.*.points.wiki` vs. `docs` aliases) and whether `scripts/wiki.sh` keeps its filename as the wiki backend in `/codeo:plan`.
   - Replace/update `tests/wiki-skill.test.sh` (e.g., `tests/docs-skill.test.sh`), `tests/close-skill.test.sh`, `tests/doctor.test.sh`, and any role/overlay tests.

### Acceptance Criteria

- [ ] `skills/close/SKILL.md` no longer mentions, offers, or runs wiki refreshes, and `tests/close-skill.test.sh` passes.
- [ ] `skills/wiki/` is replaced by `skills/docs/SKILL.md` (`/codeo:docs`), capable of independently refreshing (1) project docs, (2) man pages (when present in the repo), and (3) the GitHub Wiki (when `wiki.publish` is `true`, with diff review and explicit confirmation before pushing).
- [ ] Repo-modifying steps (`docs/` and man pages) respect branch protection and role guards (never committing directly to `main`), while wiki-only publishing keeps `wiki.sh`'s confirmation and scratch-fingerprint safety guarantees.
- [ ] All active docs, overlays, `role.sh`, `scripts/doctor.sh`, and skill inventories reference `/codeo:docs` rather than `/codeo:wiki`.
- [ ] `bash scripts/containers.sh --check`, `bash tools/shellcheck.sh`, `bash tests/mac-check.sh`, and `bash tests/run.sh` pass.

### Out of Scope

- Auto-running `/codeo:docs` on every PR or inside `/codeo:close` (it is explicitly an independent, engineer-invoked skill).
- Auto-merging any PR that `/codeo:docs` creates for `docs/` or man-page updates.

### Open Questions

For `/codeo:plan`:
- **Role & branch model for `/codeo:docs`:** How should `/codeo:docs` handle running from the home checkout vs. a feature branch when repo files (`docs/`, man pages) need edits alongside a `.wiki.git` push (e.g., create a docs branch/PR for repo edits, or allow `/codeo:docs wiki` in home and `/codeo:docs docs|man` on a working branch)?
- **Config key compatibility:** Keep `wiki.publish` and `review.*.points.wiki` unchanged (schema 1 backward-compatible), or introduce `docs.*` keys / aliases?
- **Man-page discovery for adopter projects:** Should man-page refresh be driven by project overlays/detection (`*.1` / `man/` / `codeo.1`), or configured in `.codeo/config.json`?
- **Review/generation engine:** Should `docs` and `man` refresh run in the active session directly (Claude/Antigravity) while `wiki` continues to use `scripts/wiki.sh` (`review.sh` backend), or route all three consistently?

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

- `skills/close/SKILL.md` (lines 12, step 13a lines 592–620, lines 950 and 975)
- `skills/wiki/SKILL.md`, `scripts/wiki.sh`
- `.devcontainer/scripts/role.sh` (lines 27, 42, 86), `.codeo/overlays/wiki.md`, `templates/containers/.codeo/overlays/wiki.md`
- `lib/config-keys.tsv` (`wiki.publish`, `review.agy.points.wiki.*`, `review.claude.points.wiki.*`)
- `tests/close-skill.test.sh`, `tests/wiki-skill.test.sh`, `tests/wiki.test.sh`
- Related: #322, #407, #606

## Open Questions

All user-answerable requirements, acceptance criteria, and scope boundaries were supplied in the invocation; the four architectural questions live in the draft body for `/codeo:plan`.
