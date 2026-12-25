# Issue #607 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/607 |
| Branch | `docs/607-remove-wiki-refresh-codeo-close` |
| Updated | 2026-12-25 |

## Where this stands

Round 2 is planned and approved; the three skill leases are held. Next: `/codeo:implement`, once
the round 2 plan is committed.

## Questions

### Q1 — Where does `/codeo:docs` run, and how do its `docs/` and man-page edits reach `main`?

**Why it matters:** decides the role guard kind for `docs`, whether the skill creates a branch and
pull request itself, and what `docs/home-checkout.md` has to say. A pull request with no dossier
passes `qc-verdict`, so a standalone docs pull request can merge.
**Options:**
- (recommended) Home checkout only, as `/codeo:wiki` is today. `docs`/`man` edits are made in a
  scratch worktree on a `docs/…` branch off `origin/main`; after you approve the diff it commits,
  pushes and opens a pull request (never merges). The home checkout itself is never edited. `wiki`
  publishes from `origin/main`, so a full run's wiki does not include the still-unmerged edits; the
  skill says so.
- `wiki` runs in home; `docs`/`man` run only inside an issue's container and leave uncommitted
  edits on that issue's branch.
- No role guard: it runs anywhere and only refuses to commit on `main`.

**Answer:**
(given in chat, 2026-12-25) Recommended: home checkout only, with docs/man edits in a scratch worktree on a docs/ branch and a pull request. Also: "account for home-guard.sh when editing in the scratch worktree, and when running all three scopes, skip the wiki publish step if a docs/man PR was just opened (tell me to run /codeo:docs wiki after it merges so the wiki isn't generated from stale origin/main)."

### Q2 — Keep the config keys as they are?

**Why it matters:** new `docs.*` keys or aliases add rows to `lib/config-keys.tsv`, fallback logic in
`env.sh`/`review.sh`, and a changelog `Config schema:` note.
**Options:** (recommended) keep `wiki.publish` and `review.*.points.wiki*` unchanged, since they
configure the wiki surface only, and keep the name `scripts/wiki.sh` · add `docs.*` aliases.

**Answer:**
(given in chat, 2026-12-25) Recommended: keep the keys and scripts/wiki.sh unchanged.

### Q3 — How does `/codeo:docs` find a project's man pages?

**Why it matters:** codeo has no man-page notion for adopter projects today, so this is new surface.
**Options:**
- (recommended) Detection plus an overlay: by default, tracked files named `*.1`-`*.8` that are roff
  (`.TH`/`.Dd`); an optional `docs/man` overlay point says which are generated or embedded and how to
  rebuild them (codeo's own: `tools/man-embed.sh`, `scripts/containers.sh --stamp`). None found: the
  surface is skipped with one line.
- A config key listing the man pages and their rebuild command.
- Detection only.

**Answer:**
(given in chat, 2026-12-25) Recommended: detection plus an optional docs/man overlay point.

### Q4 — Which engine does the `docs` and `man` audit?

**Why it matters:** an agy route needs new review points, prompts, schemas and a send-to-Google
consent step for two more surfaces.
**Options:** (recommended) the active session (Claude or agy, whichever runs the skill) audits and
drafts; only `wiki` keeps the `wiki.sh` → agy path with its own yes · route all three through
`review.sh`.

**Answer:**
(given in chat, 2026-12-25) Recommended: the active session audits docs and man; only wiki goes to agy.

### Q5 — What happens to an adopter's existing `.codeo/overlays/wiki.md`?

**Why it matters:** after the rename, `doctor` fails on `wiki.md` as an unknown skill, and a
`## pages` list left there would be ignored: the next publish would fall back to the default four
pages, which can drop pages from their wiki.
**Options:**
- (recommended) Hard rename to `docs role-guard` / `docs pages` (plus `docs man` if Q3), no
  fallback; `doctor` and `wiki.sh` both refuse with one line saying to rename `wiki.md` to
  `docs.md`; the changelog says so.
- `wiki.sh` falls back to `wiki.md`'s `pages` when `docs.md` has none, and `doctor` only warns.

**Answer:**
(given in chat, 2026-12-25) Recommended: hard rename, with doctor and wiki.sh refusing and saying to rename.

### Q6 — #606 also changes `templates/containers.manifest`. How should the two be ordered?

**Why it matters:** #606 (branch `docs/606-review-overhaul-codeo-1-man`, assignee kbajpai, step
`qc (working)`, sent back to implement) has changed `templates/containers.manifest`. This change
edits `.devcontainer/scripts/role.sh`, which re-stamps the same manifest. It also has `codeo.1` and
`tests/manpage.test.sh` in flight, which this change reads but does not plan to edit.
**Options:** (recommended) proceed and coordinate: whichever merges second re-runs
`bash scripts/containers.sh --stamp` · sequence after #606 · re-scope.

**Answer:**
(given in chat, 2026-12-25) Recommended: proceed and coordinate.

### Q7 — Does your Q6 answer stand for `glob:templates/containers.manifest` with #606?

**Why it matters:** `overlap.sh` reports `glob:templates/containers.manifest` against #606 (branch
`docs/606-review-overhaul-codeo-1-man`, assignee kbajpai, step `qc (working)`), the same overlap as
Q6 in its glob form. Sequencing after #606 would hold this plan's hand-off.
**Options:** proceed and coordinate · sequence after #606 · re-scope.

**Answer:**
(chosen at the question prompt, 2026-12-25) Proceed and coordinate.

### Q8 — Which non-blocking QC findings does this round fix, besides the two blocking ones?

**Why it matters:** F1 (man pages missed), F2 and F3 (stale pages) and F5 (footprint) are in this
round whatever the answer. The others are optional, and each adds a task.
**Options (any of):**
- `docs-branch.sh` robustness: `remove` run from inside the worktree (F6), ignored new files
  dropped unreported (F7), a revised publish after exit 22 in a single-branch clone (F8).
- Skill text: clean `<work>` on every exit and name the removal command for a kept worktree (F9);
  stop when the overlay's role check names another skill than `docs` (F10).
- Remove the `wiki.sh touched` verb and its tests, which have no caller (F11).

Recommended: all three. F4 (the `GIT_CONFIG_GLOBAL` test) predates this branch and stays a
follow-up issue.

**Answer:**
(chosen at the question prompt, 2026-12-25) All three: the `docs-branch.sh` fixes (F6-F8), the skill
text fixes (F9, F10) and removing `wiki.sh touched` (F11).

### Q9 — How should `docs-branch.sh manpages` recognise a man page?

**Why it matters:** it reads only the first 20 lines for `.TH` or `.Dd`, so pages with a long
header and every `pod2man` page (`.TH` on line 58) are reported as absent.
**Options:** read the whole file (recommended: simplest, and nothing is missed) · raise the limit
to 200 lines · skip leading comment and macro lines, then look.

**Answer:**
(chosen at the question prompt, 2026-12-25) Read the whole file.

## Notes

- Calls made without asking (say so if any is wrong): syntax is
  `/codeo:docs [docs] [man] [wiki] [--fresh]`, all three surfaces when none is named;
  `/codeo:close` gets no replacement hint pointing at `/codeo:docs`.
- The draft was approved by the engineer on 2026-12-25; `engineering:architecture` and `engineering:system-design` were not invoked, since Q1-Q6 had settled the choices.

## Outcome

**Plan:** `docs/plans/2026-12-25-codeo-docs-skill-607.md` — an implementation plan of seven tasks,
approved by the engineer on 2026-12-25. It is left unstaged for the engineer to review and commit.

**Decisions**
- `/codeo:docs [docs] [man] [wiki] [--fresh]` runs from the home checkout only. Docs and man edits
  are made in a marked scratch worktree on a `docs/refresh-<stamp>` branch and reach `main` by pull
  request (Q1).
- `hooks/home-guard.sh` allows the file tools in that worktree only; every git write there goes
  through a new `scripts/docs-branch.sh`.
- A run that pushed a docs branch skips the wiki and says to run `/codeo:docs wiki` after the merge (Q1).
- Config keys and `scripts/wiki.sh` keep their names (Q2).
- Man pages are detected, with an optional `docs/man` overlay point for rebuilding them (Q3).
- The active session audits docs and man pages; only the wiki goes to agy (Q4).
- Hard rename: `wiki.sh` and `doctor` refuse a leftover `wiki.md` overlay (Q5).
- Proceed and coordinate with #606 on `templates/containers.manifest` (Q6, Q7).

**Rejected:** running docs/man inside an issue container, or with no role guard; `docs.*` config
aliases; a config key for man pages; routing all three surfaces through agy; a `wiki.md` fallback;
sequencing after #606.

**Documentation changed:** `docs/wiki.md`, `home-checkout.md`, `handoff.md`, `troubleshooting.md`,
`configuration.md`, `review-engine.md`, `setting-up.md`, `container-templates.md`,
`extension-points.md`, `skills.md`, `skills-inventory.md`, `README.md`, `.devcontainer/README.md`,
`CONTRIBUTING.md`.

**Intake questions resolved:** the role and branch model (Q1), config keys (Q2), man-page discovery
(Q3) and the engine (Q4).

### Round 2
2026-12-25
(send-back from qc.md round 1)

**Plan:** `docs/plans/2026-12-25-codeo-docs-skill-607-round-2.md` — an implementation plan of four
tasks, approved by the engineer on 2026-12-25. It is left unstaged for the engineer to review and
commit. The round 1 plan is built and stays as written.

**Decisions**
- Fix all the optional findings as well as the blocking ones: the `docs-branch.sh` fixes (F6-F8), the
  skill text (F9, F10) and removing `wiki.sh touched` (F11) (Q8).
- `manpages` reads the whole file for `.TH` or `.Dd` (Q9).
- F4, the `GIT_CONFIG_GLOBAL` test failure, predates the branch and stays a follow-up issue.
- No rule text changes, so the inventory hashes stand.

**Rejected:** a 200-line limit or preamble skipping for man pages; leaving any optional finding.

**Documentation changed:** `docs/first-workflow.md`, `clock.md`, `review-engine.md`, `skills.md`.

### Footprint

```
files:      hooks/home-guard.sh, scripts/docs-branch.sh, scripts/wiki.sh, scripts/doctor.sh, skills/docs/**, skills/wiki/**, skills/close/**, lib/env.sh, lib/extension-points.tsv, .devcontainer/scripts/role.sh, .devcontainer/README.md, .codeo/overlays/docs.md, .codeo/overlays/wiki.md, templates/containers.manifest, docs/wiki.md, docs/home-checkout.md, docs/handoff.md, docs/troubleshooting.md, docs/configuration.md, docs/review-engine.md, docs/setting-up.md, docs/container-templates.md, docs/extension-points.md, docs/skills.md, docs/skills-inventory.md, docs/plans/2026-12-25-codeo-docs-skill-607.md, README.md, CONTRIBUTING.md, tests/home-guard.test.sh, tests/docs-branch.test.sh, tests/docs-skill.test.sh, tests/wiki-skill.test.sh, tests/role.test.sh, tests/role-guard.test.sh, tests/home-sync-overlays.test.sh, tests/inventory.test.sh, tests/agy-cue.test.sh, tests/skills.test.sh, tests/wiki.test.sh, tests/doctor.test.sh, tests/close-skill.test.sh, tests/fixtures/wiki-lib.sh, tests/fixtures/skills-inventory.rules.sha256, changelog.d/607.md, docs/first-workflow.md, docs/clock.md, tests/clock-skills.test.sh, docs/plans/2026-12-25-codeo-docs-skill-607-round-2.md
wiki:       none
exclusive:  skill:close, skill:docs, skill:wiki
sequenced:  beside #606 — templates/containers.manifest (Q6); beside #606 — glob:templates/containers.manifest (Q7)
```

## Log
- 2026-12-25 — Q1-Q6 raised · cost: codeo 1.9.0 · 2m · fable-5-2 87k in + 507k cached / 5k out · sonnet-5-6 216k in + 562k cached / 13k out · time: model 2m19s · tools 0m03s · network 0m00s · engineer 0m00s · idle 0m00s · wall 2m22s · on macos-arm64
- 2026-12-25 — planned: docs/plans/2026-12-25-codeo-docs-skill-607.md · cost: codeo 1.9.0 · 12m · fable-5-2 87k in + 507k cached / 5k out · sonnet-5-6 310k in + 3.2M cached / 44k out · time: model 5m23s · tools 0m03s · network 0m22s · engineer 5m48s · idle 0m00s · wall 11m36s · on macos-arm64
- 2026-12-25 — Q8-Q9 raised · cost: codeo 1.9.0 · 2m · fable-5-2 285k in + 903k cached / 7k out · time: model 1m33s · tools 0m03s · network 0m00s · engineer 0m00s · idle 0m00s · wall 1m36s · on macos-arm64
- 2026-12-25 — planned: docs/plans/2026-12-25-codeo-docs-skill-607-round-2.md (engineering skills not invoked: no new component or choice) · cost: codeo 1.9.0 · 10m · fable-5-2 300k in + 2.5M cached / 19k out · sonnet-5-6 295k in + 339k cached / 3k out · time: model 3m29s · tools 0m03s · network 0m09s · engineer 5m59s · idle 0m00s · wall 9m40s · on macos-arm64
