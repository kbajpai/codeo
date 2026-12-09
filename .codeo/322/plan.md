# Issue #322 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/322 |
| Branch | `docs/322-add-user-facing-github-wiki` |
| Updated | 2026-12-09 |

## Where this stands

Planned: the plan is `docs/plans/2026-12-09-user-facing-wiki-322.md` with its reference doc `docs/wiki.md`, approved and left unstaged. Nothing is open; the leases `skill:close` and `skill:wiki` are held. The next step is `/codeo:implement`.

## Questions

### Q1 — What does "the `wiki` module is switched on" mean for a wiki nobody writes by hand?

**Why it matters:** the issue says to switch on `modules: ["wiki"]`. Today that module means something else: wiki pages are files in the repository at `wiki/<Page>.md` (`scripts/overlap.sh` reads them that way), `/codeo:plan` names them as documentation tasks, `/codeo:implement` writes them by hand and `/codeo:qc` judges them against the diff. Switched on here, every later plan in this repository would have to name hand-edited wiki pages, which the issue puts out of scope ("hand-written wiki content, and editing wiki pages directly"). The generated pages also cannot be committed under `wiki/` by `/codeo:close`: they are made after the merge, and nothing commits to the base branch then.

**Options:**

- **A. A switch of its own (recommended).** The generated wiki lives only in `<repo>.wiki.git`. A new config key turns the step on (my proposal: `wiki.publish: true`, default off). `modules: ["wiki"]` keeps its present meaning and stays off in this repository. This departs from the issue's Configuration line, and the plan would say so.
- **B. Switch `wiki` on and change what it means.** The module then means "a generated, published wiki"; `plan`, `implement`, `qc`, `triage` and `overlap.sh` stop treating `wiki/<Page>.md` as hand-written pages. A behaviour change for any project that uses the module today, and a much larger diff.
- **C. Both at once.** `wiki` on as it is today (in-repo, hand-written pages) and the generated wiki beside it. I do not recommend it: two things called "the wiki".

**Answer:**
A. A switch of its own (engineer, 2026-12-09: "go with your picks"). `modules: ["wiki"]` keeps its present meaning and stays off here; a new key turns the generated wiki on.

### Q2 — Is this for any project that installs codeo, or for this repository first? (open at intake)

**Why it matters:** the mechanism (scratch copy, agy call, checks, diff, gated push) is the same either way and lives in the plugin. What differs is the page list and the brief agy gets: "Home, Quickstart, Skills, Troubleshooting, `_Sidebar`" and "what each skill does" are codeo's own. A general feature needs the page list to come from the project, plus tests and docs for a project that has none.

**Options:**

- **A. General mechanism, project-supplied page list (recommended).** Off by default (Q1's switch). The pages and a one-line brief for each come from the project, in a new overlay section (my proposal: `.codeo/overlays/wiki.md`, section `pages`), with a small default (Home, Getting started, Troubleshooting, `_Sidebar`) when the project supplies none. codeo's own list is this repository's overlay.
- **B. This repository only, for now.** The page list is fixed in the prompt. Smaller, but the skill and the `/codeo:close` step still ship in the plugin to every project, so they would have to refuse or stay silent elsewhere, and a follow-up issue would generalise it.

**Answer:**
A. General mechanism, project-supplied page list (engineer, 2026-12-09: "go with your picks"). Off by default; codeo's own page list is this repository's overlay.

### Q3 — What turns agy on for this step, given that only your words do today?

**Why it matters:** `docs/review-engine.md` says "Only the engineer's words in the invocation turn agy on … No configuration key does, so a project can never turn agy on for the engineer", and `/codeo:close` today stops when it hears the cue ("has no review point"). A wiki step inside `/codeo:close` runs agy with no cue in the invocation, and sends `docs/` to Google.

**Options:**

- **A. Your yes to the offer is the cue (recommended).** After a merge that touched `docs/`, `/codeo:close` prints the manifest (which files, how many bytes go to agy) and asks "refresh the wiki?". agy runs only on a yes given in that turn; a no, or no answer, runs nothing. Config only makes the offer appear. That gives two answers per refresh: one before agy runs, one before the push. `docs/review-engine.md`'s cue rule is reworded to cover it, and `/codeo:close`'s "no review point" line stays for the review cue.
- **B. A word in the invocation.** `/codeo:close wiki` (or `agy`) is required; without it the step only prints one line saying the wiki may be stale and how to refresh it. Strictest reading of the present rule, but the first acceptance criterion ("`/codeo:close` offers to refresh the wiki") becomes "offers when asked".
- **C. Config alone.** With the switch on, agy runs without a question and only the push is gated. I do not recommend it: it reverses #312's rule.

**Answer:**
A. Your yes to the offer is the cue (engineer, 2026-12-09: "go with your picks"). agy runs only on a yes given after the manifest; a second yes gates the push.

### Q4 — Where does the on-demand run live, and what does `/codeo:close` do with a long run? (second question open at intake)

**Why it matters:** the issue wants the step in `/codeo:close` and on demand. agy may take up to `review.agy.timeout` (600 s by default) per call, and the first publish is every page at once: a long wait and a long diff inside a close. On demand also has no workflow lock to run under, and `/codeo:close` runs in the issue's container while an on-demand run would naturally be in the home checkout.

**Options:**

- **A. A new skill, `/codeo:wiki`, plus an offer in `/codeo:close` (recommended).** One script (`scripts/wiki.sh`) does everything; a twelfth skill, `/codeo:wiki`, runs it on demand outside the lock, in the home checkout, like `/codeo:cleanup`. `/codeo:close` Phase 3 makes the offer after step 13 and, on a yes, runs the same steps before the lock is released. The first publish (bootstrap) is done with `/codeo:wiki`, not inside a close.
- **B. A, but `/codeo:close` never generates.** After a merge that touched `docs/` it only says the wiki is stale and names `/codeo:wiki` as a next step. Keeps close short and never waits on agy, but the first two acceptance criteria ("offers to refresh the wiki and shows the diff", "with the engineer's yes the pages are pushed") would be met by `/codeo:wiki`, not by `/codeo:close`, so the issue's criteria would need your edit.
- **C. No new skill.** Only the `/codeo:close` step, with `/codeo:close --wiki` as the on-demand form. But a close needs a lock and a merged pull request, so "on demand" would work only at the end of a workflow.

**Answer:**
A. A new skill, `/codeo:wiki`, plus an offer in `/codeo:close` (engineer, 2026-12-09: "go with your picks"). The first publish is `/codeo:wiki`, not a close.

### Q5 — What may be handed to agy as source?

**Why it matters:** everything handed over goes to Google. The repository is public, so nothing here is secret, but the size decides cost, the timeout and how the helper is built. `docs/*.md` without `docs/plans/` is about 554 KB; `README.md` plus the eleven `SKILL.md` files another 318 KB; the whole committed tree is about 9 MB. The issue says "derived from `docs/` and the code".

**Options:**

- **A. A fixed, small set (recommended).** `README.md`, `docs/*.md` (never `docs/plans/`, never `.codeo/`), and for "the code" only each skill's name and description from its `SKILL.md` front matter. The same dossier guards as `review.sh` apply. In a general feature (Q2 A) the set is `README.md` plus the pages under `docsDir`.
- **B. The whole committed tree** (`git archive` of the base branch without `.codeo/`), as `review.agy.repoContext` does today. agy can check any claim against code, at 9 MB a run.
- **C. A, and the tree only when `review.agy.repoContext` is already `true`.**

**Answer:**
A. A fixed, small set (engineer, 2026-12-09: "go with your picks"): `README.md`, the pages under `docsDir` (never `docs/plans/`, never `.codeo/`), and each skill's name and description.

### Q6 — Should each refresh rewrite every page, or change only what the docs change calls for?

**Why it matters:** a model asked to write a page twice words it differently twice. If every refresh regenerates everything, every diff you review after the first is the whole wiki reworded, and the review gate stops being a real review.

**Options:**

- **A. Update in place (recommended).** agy is handed the current wiki pages beside the sources and told to keep each page's text unless a source now says otherwise; the diff then shows what moved. `/codeo:wiki --fresh` regenerates from nothing when you want that.
- **B. Always fresh.** Simplest; the diff is the whole wiki every time.
- **C. Only the affected pages.** The page list (Q2) names each page's source files, and a refresh regenerates only pages whose sources the merge touched. Smallest runs and diffs, but the mapping is one more thing to keep right, and a page can go stale when its mapping is incomplete.

**Answer:**
A. Update in place (engineer, 2026-12-09: "go with your picks"); `--fresh` regenerates from nothing.

### Q7 — Who checks the generated pages against `docs/` before you see the diff, and what can you answer at the gate?

**Why it matters:** the eighth acceptance criterion ("no published page states something that `docs/` or the code contradicts") is "checked by review of the generated pages". You asked for agy's own take, not a copy of Claude's draft, so Claude must not rewrite pages; but a diff of many pages is a lot for one reader to fact-check alone.

**Options:**

- **A. Script checks, then Claude's notes beside the diff (recommended).** The script refuses output that is not a set of pages (wrong names, a page outside the list, a link to a page that does not exist, a file path outside the wiki, an empty or oversized page). Then Claude reads the pages against the sources and lists suspected contradictions next to the diff; it edits nothing. You answer *publish*, *regenerate* or *discard*.
- **B. Script checks only.** You are the only fact-checker.
- **C. A, and you may also publish some pages and hold others back.** More control, but a held-back page leaves the wiki half-updated and the sidebar may point at old text.

**Answer:**
A. Script checks, then Claude's notes beside the diff (engineer, 2026-12-09: "go with your picks"). Claude edits nothing. Answers at the gate: publish, regenerate, discard.

### Q8 — The wiki repository does not exist and agy is signed out here: who does the first publish, and when?

**Why it matters:** `codeo.wiki.git` is not there (GitHub creates it only when a first page is saved in the browser), and agy 1.5.26 in this container reports `sign-in=no`. Two acceptance criteria (the wiki has Home, a quickstart, skills, troubleshooting and a `_Sidebar`; no page contradicts `docs/`) can only be shown true by a real run and a real push, which the test suite never does (tests use the stub).

**Options:**

- **A. Before the pull request, as the plan's last task (recommended).** You save a placeholder first page in the GitHub UI and sign agy in (`agy` in the container's terminal); the last task then runs the real generation from this branch, shows you the diff and pushes on your yes. `/codeo:qc` can read the published wiki. The wiki goes public before the feature merges.
- **B. After the merge.** The plan ends at the mechanism, proved with the stub. You run `/codeo:wiki` once after merging, and those two criteria are confirmed then, outside the workflow; `/codeo:qc` would record them as not verifiable before the merge.

Either way: may the plan step also run a short real-agy spike once you have signed in? I need two facts nothing in the repository records: whether agy's `structured_output` can carry several whole Markdown pages in one answer within the timeout, and how large an input it accepts. The spike would send only public `docs/` content.

**Answer:**
A. Before the pull request, as the plan's last task, and yes to the spike (engineer, 2026-12-09: "go with your picks"). The spike waits until you have signed agy in and saved a first wiki page; the plan names both as your actions.

### Q9 — This plan and #294 both change `docs/setting-up.md`: how do they go together?

**Why it matters:** the overlap check printed `294	glob:docs/setting-up.md`. #294 (`feat/294-run-live-checks-post-merge`, assignee kbajpai, at `plan`, with `implement.md` Q1 and Q2 waiting on the engineer) lists `docs/setting-up.md` in its footprint, beside `.devcontainer/README.md`, `docs/quickstart.md` and `tests/host-launch.test.sh`. Here only Task 6 touches it, to add one row to the doctor table. Nothing else in the two footprints is shared. It is a one-row addition, so a textual conflict is likely small. #326 (`feat/326-widen-agy-beyond-review-context`, at `init`) has no footprint yet; its title suggests it will touch `scripts/review.sh` and `docs/review-engine.md`, which this plan also changes, and the check will catch it once it has one.

**Options:**

- **Proceed and coordinate (recommended).** Task 6's page edit goes last, after a rebase on `main`, so whichever merges second resolves one table row. `sequenced:` records `beside #294`.
- **Sequence after #294.** Wait for #294's pull request to merge before Task 6. Cleanest, but #294 waits on you for two questions and this plan has no other dependency on it.
- **Re-scope.** Drop the `docs/setting-up.md` row (the doctor row is still described in `docs/wiki.md` and `docs/troubleshooting.md`), so the footprints no longer overlap.

**Answer:**
Proceed and coordinate (engineer, 2026-12-09: "go with your picks"). Task 6's `docs/setting-up.md` edit goes last, after a rebase on `main`.

### Q10 — This plan and #325 both change the agy fixtures and `docs/review-engine.md`: how do they go together?

**Why it matters:** the overlap check printed `325	glob:docs/review-engine.md`, `325	glob:tests/agy-fixtures.test.sh` and `325	glob:tests/fixtures/agy/**`. #325 (`feat/325-decide-prove-real-read-only`, assignee kbajpai, at `plan` with its Q7 waiting on the engineer) is deciding and proving whether agy can be made really read-only; its footprint is the agy fixtures, `tests/agy-fixtures.test.sh`, `tests/review-docs.test.sh` and `docs/review-engine.md`. Here: Task 1 adds `pages-spike.txt` and a README row under `tests/fixtures/agy/` and a case in `tests/agy-fixtures.test.sh`; Task 3 adds a stub mode and `pages-sample.json` there; Task 9 adds a paragraph and a table row to `docs/review-engine.md`. These are additions beside #325's edits, but #325's result may change what the review engine page says about plan mode, which this plan's new text repeats ("plan mode is agy's own layer, not a boundary").

**Options:**

- **Proceed and coordinate (recommended).** The fixture additions are new files and new lines, so they merge cleanly; Task 9's `docs/review-engine.md` edit goes last, after a rebase on `main`, and quotes the page's own wording for plan mode rather than restating it, so #325's change to that wording carries over. `sequenced:` records `beside #325`.
- **Sequence after #325.** Wait for #325's pull request to merge before starting. Safest for the plan-mode wording, but #325 waits on you for a question and this plan has no other dependency on it.
- **Re-scope.** Drop the `docs/review-engine.md` edit and the `tests/agy-fixtures.test.sh` case (record the spike in `docs/wiki.md` and the fixtures README only), which shrinks the overlap to the fixtures directory.

**Answer:**
Proceed and coordinate (engineer, 2026-12-09). Task 9's `docs/review-engine.md` edit goes last, after a rebase on `main`, and quotes the page's own plan-mode wording.

### Q11 — #325 also lists `tests/fixtures/agy/README.md`: does Q10's answer cover it?

**Why it matters:** the overlap check printed `325	glob:tests/fixtures/agy/README.md` after Q10 was answered, because Q10 named `tests/fixtures/agy/**` and the check pairs the exact path separately. #325 (`feat/325-decide-prove-real-read-only`, assignee kbajpai, at `plan`) changes the same fixtures README as Task 1 here, which adds one row to its table.

**Options:**

- **Proceed and coordinate (recommended).** The same answer as Q10: one added table row, merged by whichever lands second. `sequenced:` records `beside #325`.
- **Sequence after #325.** Wait for it.
- **Re-scope.** Drop the README row; the spike is recorded in `pages-spike.txt` and `docs/wiki.md` only.

**Answer:**
Proceed and coordinate (engineer, 2026-12-09: "go with your picks"). One added table row in `tests/fixtures/agy/README.md`.

### Q12 — #326 changes the review script, its config keys and four agy documents this plan also changes: how do they go together?

**Why it matters:** the overlap check printed, for #326, `326	glob:scripts/review.sh`, `326	glob:lib/config-keys.tsv`, `326	glob:lib/env.sh`, `326	glob:docs/configuration.md`, `326	glob:docs/review-engine.md`, `326	glob:docs/skills.md`, `326	glob:docs/skills-inventory.md`, `326	glob:tests/agy-cue.test.sh`, `326	glob:tests/agy-fixtures.test.sh`, `326	glob:tests/fixtures/agy/**` and `326	glob:tests/fixtures/skills-inventory.rules.sha256`. #326 (`feat/326-widen-agy-beyond-review-context`, assignee kbajpai, at `init` with its Q7 and Q8 waiting on the engineer) adds three more agy roles (a context map at `/codeo:init`, blind spec tests, release notes) and its issue says it builds on #322. Its exclusive resources are `skill:init` and `skill:implement`; this plan's are `skill:close` and `skill:wiki`, so no lease collides. The collisions are textual and in the middle of `scripts/review.sh`'s `run` (where the review point is accepted and the prompt and schema are chosen), in `lib/config-keys.tsv` and `lib/env.sh` (new keys added beside each other), in the docs tables and in `tests/fixtures/skills-inventory.rules.sha256`, a single hash file that every new skill rule changes. Two plans adding a review point to one function and a hash to one file will conflict whenever they merge second, and the hash has to be regenerated by whoever does.

**Options:**

- **Proceed and coordinate (recommended).** This plan keeps its `review.sh` change to one self-contained block (the `wiki` point's prompt, schema and validation selected through a small lookup, not by editing the existing case arms), regenerates the inventory hash last with `bash tests/inventory.test.sh --update` after a rebase, and puts its new keys and doc rows in their own lines. Whichever merges second rebases and regenerates the hash. `sequenced:` records `beside #326`.
- **Sequence after #326.** #326 is at `init` with two questions open and may be far off; this plan would wait for it and then build on its generalised review points.
- **Sequence #326 after this plan.** Not this plan's decision; it would need #326's owner to agree. Listed because #326's issue already names #322 as prior art.
- **Re-scope.** Not practical: the `wiki` point is the plan's centre.

**Answer:**
Proceed and coordinate (engineer, 2026-12-09: "go with your picks"). The `review.sh` change stays one self-contained block; the inventory hash is regenerated last, after a rebase.

## Notes

Calls I intend to make without asking. Say so under any answer if one is wrong.

- **agy never writes a file.** #324 found that agy outside plan mode can write outside its working directory, so the generation runs in `--mode plan`, from a scratch directory, exactly as reviews do. agy answers with JSON (`{"pages": [{"name": …, "content": …}]}` under a schema); the script validates it and the script, not agy, writes the pages. This is what makes the fifth criterion provable with the stub: the test hands the stub a writable stand-in repository and wiki clone and shows both unchanged. Gemini's `--add-dir` with `accept-edits` is not used.
- **The source is the base branch, not the issue branch:** the committed tree at the merge commit on `origin/<base>` for a close, and `origin/<base>`'s tip for an on-demand run. Uncommitted files are never sent.
- **"Touched `docs/`" is read from the merged pull request's file list** against the configured `docsDir`, not from a local diff: a squash merge leaves no usable ancestry.
- **The wiki is a mirror of the generated set.** A page in the wiki that the run did not produce is shown in the diff as a deletion and removed on a yes. Direct edits in the GitHub UI are therefore overwritten, which the issue's out-of-scope list implies; the Home page will say the wiki is generated.
- **The wiki clone lives outside the repository** (a `mktemp -d` clone, removed afterwards), pushed over the same credentials `gh` uses. Nothing is added to the permission allow-list.
- **One code path for every agy call.** The generation reuses `review.sh`'s settings (`review.agy.*`), guards, timeout, process-group kill, `brain/` cleanup and failure causes, either as a new mode of that script or through a shared library file; which of the two is a design detail for the plan.
- **Failure never fails a close.** Every cause (not installed, not signed in, timed out, agy error, unusable output, no wiki repository, clone or push refused) ends the wiki step with one `codeo:` line naming the cause and `/codeo:wiki` as the retry, and the close carries on to release the lock.
- **`/codeo:doctor` gets a `wiki` row,** printed only when the switch is on: ok when `<repo>.wiki.git` answers `git ls-remote`, a warning with what to do when it does not. Like the `agy` row it never fails doctor.

Found during exploration:

- #294 (`feat/294-run-live-checks-post-merge`, kbajpai, at `init` with its plan questions open) has no footprint yet and has changed no file. Its title suggests it will also edit `skills/close/SKILL.md`. The overlap check comes with the footprint, later in this step, and may add a question then.
- This plan will touch several skills (`close`, `doctor`, and `wiki` if Q4 is A), so its footprint will name `exclusive: skill:close`, `skill:doctor` and `skill:wiki`.

## Outcome

| | |
|---|---|
| Plan | `docs/plans/2026-12-09-user-facing-wiki-322.md` (unstaged, approved 2026-12-09) |
| Reference doc | `docs/wiki.md` (written with the plan, unstaged; Task 9 finishes it) |
| Shape | both: an executable plan under `docs/plans/` with a `**Spec:**` line pointing at the reference doc |

**Decisions** (Q1-Q8, each the recommended option):
- **Switch:** a new key `wiki.publish` (default `false`); `modules: ["wiki"]` keeps meaning hand-written pages in the repository and stays off here. This departs from the issue's Configuration line, which the plan and the changelog say.
- **General mechanism:** the page list and per-page briefs come from the overlay `.codeo/overlays/wiki.md` (section `pages`), with a default list; codeo's own list is this repository's overlay. This settles the issue's open question: the skill is available to any project that installs codeo, off by default.
- **agy's cue:** the engineer's yes to the offer, given after the manifest, runs agy; a second yes gates the push. `docs/review-engine.md`'s "only the engineer's words turn agy on" stays true.
- **Where it runs:** a new home-only skill `/codeo:wiki` (on demand, and the first publish) plus step 13a of `/codeo:close`, which never fails the close. This settles the issue's second open question: the first publish is a separate on-demand run.
- **Sources:** `README.md`, top-level pages under `docsDir`, each skill's name and description, read from `origin/<base>`; never `docs/plans/`, `.codeo/` or a dossier-headed file (`docs/dossier.md` is left out).
- **Update in place** (`--fresh` regenerates); a **mirror** of the produced set; **script checks, then Claude's notes beside the diff**, Claude edits nothing; answers *publish*, *regenerate*, *discard*.
- **agy writes nothing:** plan mode, scratch directory, answers JSON; `wiki.sh` writes the pages. Gemini's `--add-dir` with `accept-edits` is rejected.
- **First publish** is the plan's last task, after the engineer saves a first wiki page and signs agy in; the plan opens with a short real-agy spike (Task 1) that decides one call versus one call per page.

**Options rejected:** Gemini's write-access design; Claude drafting with agy reviewing; a model-free sync; turning on `modules: ["wiki"]`; a close-only step with no on-demand skill.

**Documentation the plan changes:** new `docs/wiki.md`; `docs/skills.md`, `docs/skills-inventory.md`, `docs/review-engine.md`, `docs/configuration.md`, `docs/extension-points.md`, `docs/troubleshooting.md`, `docs/handoff.md`, `docs/setting-up.md`, `README.md`.

**Intake questions resolved here:** both of init.md's open questions (general availability; first publish separate from the close).

**Overlaps** (all answered *proceed and coordinate*, recorded in `sequenced:`): #294 on `docs/setting-up.md` (Q9), #325 on the agy fixtures and `docs/review-engine.md` (Q10, Q11), #326 on the review script, its config keys and four agy documents (Q12). Leases taken: `skill:close`, `skill:wiki`.

### Footprint

```
files:      scripts/wiki.sh, scripts/review.sh, scripts/github.sh, scripts/doctor.sh, lib/wiki/prompt.txt, lib/wiki/pages.schema.json, lib/wiki/default-pages.txt, lib/config-keys.tsv, lib/env.sh, lib/extension-points.tsv, skills/wiki/SKILL.md, skills/close/SKILL.md, .devcontainer/scripts/role.sh, templates/containers.manifest, .codeo/config.json, .codeo/overlays/wiki.md, tests/wiki.test.sh, tests/review-wiki.test.sh, tests/wiki-skill.test.sh, tests/close-skill.test.sh, tests/agy-cue.test.sh, tests/agy-fixtures.test.sh, tests/doctor.test.sh, tests/github.test.sh, tests/readme.test.sh, tests/role.test.sh, tests/role-guard.test.sh, tests/fixtures/agy/stub-agy.sh, tests/fixtures/agy/pages-sample.json, tests/fixtures/agy/pages-spike.txt, tests/fixtures/agy/README.md, tests/fixtures/skills-inventory.rules.sha256, docs/wiki.md, docs/skills.md, docs/skills-inventory.md, docs/review-engine.md, docs/configuration.md, docs/extension-points.md, docs/troubleshooting.md, docs/handoff.md, docs/setting-up.md, README.md, changelog.d/322.md, docs/plans/2026-12-09-user-facing-wiki-322.md
wiki:       none
exclusive:  skill:close, skill:wiki
sequenced:  beside #294 — docs/setting-up.md, one doctor-table row, edited last after a rebase (Q9); beside #325 — docs/review-engine.md, tests/agy-fixtures.test.sh, tests/fixtures/agy/**; additions only, review-engine edit last after a rebase (Q10); beside #325 — tests/fixtures/agy/README.md, one table row (Q11); beside #326 — scripts/review.sh, lib/config-keys.tsv, lib/env.sh, docs/configuration.md, docs/review-engine.md, docs/skills.md, docs/skills-inventory.md, tests/agy-cue.test.sh, tests/agy-fixtures.test.sh, tests/fixtures/agy/**, tests/fixtures/skills-inventory.rules.sha256; one self-contained review.sh block, hash regenerated last after a rebase (Q12)
```

## Log

- 2026-12-09 — Q1-Q8 raised · cost: codeo 1.1.0 · 3m · fable-5-2 125k in + 1.1M cached / 14k out
- 2026-12-09 — Q1-Q8 answered, plan drafted and presented for approval · cost: codeo 1.1.0 · 3m · sonnet-5-5 164k in + 1.3M cached / 26k out
- 2026-12-09 — plan approved and written; footprint committed; overlap with #294 raised as Q9 · cost: codeo 1.1.0 · 34m · sonnet-5-5 174k in + 2.4M cached / 34k out
- 2026-12-09 — Q9 answered; overlap with #325 raised as Q10 · cost: codeo 1.1.0 · 35m · sonnet-5-5 178k in + 3.2M cached / 37k out
- 2026-12-09 — Q10 answered; overlaps with #325 (README) and #326 raised as Q11, Q12 · cost: codeo 1.1.0 · 86m · sonnet-5-5 182k in + 4M cached / 41k out
- 2026-12-09 — planned: docs/plans/2026-12-09-user-facing-wiki-322.md · cost: codeo 1.1.0 · 1m · sonnet-5-5 5k in + 1.2M cached / 6k out
