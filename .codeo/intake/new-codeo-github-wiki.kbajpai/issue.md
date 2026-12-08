# Issue (draft) — maintain a GitHub Wiki for codeo

| | |
|---|---|
| Issue | not filed yet |
| Branch | none |
| Updated | 2026-12-08 |

## Where this stands

Request restated: codeo has no GitHub Wiki today, and nothing keeps one current. The engineer asked
for an issue to add, update and maintain a wiki, and pasted Gemini's proposal (a `generate-wiki`
skill whose script clones `.wiki.git`, runs `agy -p` headless over the repo and the wiki clone,
then commits and pushes). No duplicate found (searched "wiki" and "agy"; only unrelated closed
issues, and #312 which added agy as a reviewer).

Checked against the repo:
- Wikis are switched on for kbajpai/codeo, but `codeo.wiki.git` does not exist yet (not found on
  the remote): GitHub makes it only once a first page is saved in the UI.
- The plugin already has a `wiki` module (`modules: ["wiki"]`) that `/codeo:plan`, `/codeo:implement`,
  `/codeo:qc` and `overlap.sh` read (`wiki/<Page>.md`, `wiki:` footprint lines). It never creates or
  publishes a wiki. Gemini's proposal does not mention it.
- agy flags `-p`, `--add-dir`, `--mode accept-edits`, `--output-format text` all exist in
  `tests/fixtures/agy/help.txt` (agy 1.5.25). But #312 kept agy read-only and fed it a scratch copy
  of chosen files, because codeo's guards do not hold under agy; Gemini's script gives agy write
  access to the real repo (`--add-dir $REPO_ROOT` with `accept-edits`) and pushes with no review.
- Gemini says to authenticate agy with `GEMINI_API_KEY` in CI; the repo records OAuth credentials
  in `~/.gemini/…` and a dev-container rebuild signs agy out.
- Gemini's script ends `git push origin HEAD` with no engineer gate; codeo gates every outward
  write (issue filing, PRs) behind approval.
- Gemini's `.claude/settings.json` allow-list (`Bash(agy *)`) would let any agy call run unprompted.
- Gemini's layout is fine mechanically (`skills/<name>/SKILL.md` is how the plugin finds skills),
  but a new skill here also has to be in `docs/skills.md`, `docs/skills-inventory.md` and the
  tests, and codeo skills sit inside the workflow lock/dossier model.

## Questions

### Q1 — What is the wiki for?

**Why it matters:** decides the content and who maintains it.

Options: (a) user-facing docs mirroring `docs/` (quickstart, setup, skills, troubleshooting);
(b) a generated architecture/module overview; (c) both; (d) something else.

**Answer:**
_Pending._

### Q2 — Source of truth

**Why it matters:** `docs/` is reviewed in PRs; a wiki is a separate git repo with no review.

Options: (a) `docs/` stays authoritative and the wiki is a published copy/mirror; (b) the wiki is
authored on its own; (c) the wiki holds only what `docs/` does not (overview, FAQ).

**Answer:**
_Pending._

### Q3 — Who writes the pages?

**Why it matters:** Gemini's design hands the whole job to agy. #312 deliberately made agy a
read-only reviewer.

Options: (a) Claude drafts, agy optionally reviews, as with the other review points; (b) agy
writes pages, as Gemini proposes; (c) a plain script that syncs `docs/` pages with no model.

**Answer:**
_Pending._

### Q4 — When does it update?

Options: (a) on demand only (a skill the engineer runs); (b) as a step of `/codeo:close` after a
merge, when the diff touched docs; (c) CI on merge to main; (d) `/codeo:triage` flags a stale wiki.

**Answer:**
_Pending._

### Q5 — Review before publishing?

**Why it matters:** a push to `.wiki.git` is public and outside any PR.

Options: (a) show the diff and publish only on the engineer's yes (recommended, matches the rest
of codeo); (b) push straight away as Gemini's script does.

**Answer:**
_Pending._

### Q6 — Scope of this issue

Options: (a) one issue covering bootstrap (first page, enabling the wiki, the `wiki` module in
`.codeo/config.json`), the content, and the update mechanism; (b) split: bootstrap and content
first, automation as a follow-up. Is shipping it as a generally available codeo skill (for any
project that installs the plugin) in scope, or only for this repo?

**Answer:**
_Pending._
