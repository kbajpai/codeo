# Issue #491 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/491 |
| Branch | `fix/491-check-ruleset-claims-under-gate` |
| Updated | 2026-12-20 |

## Where this stands

Done. Round 2 is approved and written to `docs/plans/2026-12-20-doctor-claims-under-local-installed-plugin-pin-491-round-2.md`, unstaged for the engineer to review and commit; round 1 stays as built. Nothing is open. The next step is `/codeo:implement`.

## Questions

### Q1 — Under `gate.mode: local`, what does `ruleset-claims` say when the rulesets cannot be read?

**Why it matters:** `ruleset-claims` will read the rulesets under a committed `local` (the list, then each ruleset by id; the base branch's effective rules are still not read, and the other six rows stay `ok … not checked, gate.mode is local`). The acceptance criteria cover a readable answer only. `docs/gate.md` says the local gate exists for a private repository on GitHub Free, where "a branch ruleset is not available", and on such a repository GitHub is expected to refuse the rulesets API (a 403 asking for an upgrade; I could not confirm the exact answer from here, since `kbajpai/codeo` is public and answers normally). So the choice below decides whether every such project gets a failing `doctor` from this change. It also decides the row when `gh` is missing or the network is down.
**Options:**
- **Fail on any unreadable answer, except "rulesets are not available on this plan", which is `ok` (recommended).** `gh` missing: `fail ruleset-claims: gh is not installed`. A list or a ruleset that cannot be read: `fail ruleset-claims: could not read rulesets of <repo>: …`, the text the `github` path prints today. Only an answer that says the plan has no rulesets (HTTP 403 whose message asks to upgrade the plan or make the repository public) is `ok ruleset-claims: rulesets are not available for <repo>, so none blocks codeo-claim/** or codeo-live/**`: no ruleset can be enforced there, so none can block a claim. The plan would pin the recognised message in a test, and name in the docs that an unrecognised refusal fails. The cost: the match rests on GitHub's wording, which I cannot observe here; if you have a private Free repository at hand, its answer to `gh api repos/<owner>/<name>/rulesets` would settle the pattern.
- **Fail on every unreadable answer, no exception.** The same rule as the `github` path ("nothing passes on an unreadable answer"). Simplest, but a local project on a plan without rulesets then fails `doctor` forever, for a risk it cannot have.
- **`unverified` on every unreadable answer.** Printed as `ok` (⚠️ in the table), exit status untouched. Never breaks a local project, but a network error or a missing `gh` then hides a blocking ruleset behind a quiet `ok`, which is the gap this issue closes.

**Answer:**
Fail on any unreadable `rulesets` answer under `local`, except GitHub's plan-unavailable 403 (`Upgrade to GitHub Pro or make this repository public to enable this feature`), which reports `ok`. Keep generic 403s (permissions, rate limit) failing closed. _(the engineer's words from the chat reply of 2026-12-20, entered here verbatim)_

### Q2 — On a direct run, which plugin does `plugin-pin` judge, and in which words?

**Why it matters:** the row compares the version of the tree `doctor.sh` runs from with `plugin.ref`. Run as `bash scripts/doctor.sh` from a `codeo` checkout, that tree is the checkout, so an older installed plugin is never looked at (reproduced, see Notes). The fix has to find the installed plugin, and the criterion "prints the same `plugin-pin` result as `/codeo:doctor`" can be read as the same row text or only the same status. What I would build: read the installed-plugins file the `superpowers` row already reads (`CODEO_PLUGINS_FILE`, else `$CLAUDE_CONFIG_DIR/plugins/installed_plugins.json`); take the `codeo@…` entry whose `projectPath` is this project, else the user-scope one; when `doctor.sh` is not running from that entry's `installPath`, it is a direct run. With no such file or no `codeo` entry (CI, a gatekeeper that has no plugin installed) the row stays as it is today.
**Options:**
- **Judge the installed plugin instead, same text as `/codeo:doctor` (recommended).** On a direct run the row's version is the installed one, and every line is byte-for-byte what `/codeo:doctor` prints there: `fail plugin-pin: this plugin is 1.3.0 but plugin.ref pins 1.4.0; install the pinned release with: …`. It meets the criterion literally and adds no wording to document. The cost: "this plugin" then means the installed plugin, not the checkout the script ran from, and a checkout whose own `plugin.json` disagrees with the pin is no longer reported on a direct run where a plugin is installed (the release checklist checks that version separately).
- **Judge the installed plugin, with its own words.** The same decision, but the row says `the installed plugin is 1.3.0 but plugin.ref pins 1.4.0; …` and `ok plugin-pin: the installed plugin is 1.4.0, as plugin.ref pins`. Clearer about what was read; the status matches `/codeo:doctor` but the text does not, so the criterion is met only in its looser reading, and `docs/troubleshooting.md` gains a second set of lines.
- **Judge both.** The running tree as today, and the installed plugin as well; the row fails when either differs from the pin and names which. Loses nothing, but a development checkout ahead of the pin (`1.4.1-dev`, or a bumped version before a release) would differ from `/codeo:doctor` on purpose, and the row needs combined wordings.

**Answer:**
Judge the installed plugin (from the installed-plugins file the `superpowers` row reads) using the exact same wording `/codeo:doctor` prints. Fall back to the running tree's version when no installed `codeo` entry exists (e.g. CI or standalone runs). _(the engineer's words from the chat reply of 2026-12-20, entered here verbatim)_

### Q3 — One pull request for both gaps, or two?

**Why it matters:** the two fixes share a file (`scripts/doctor.sh`) but not a hunk: `ruleset-claims` is the fetch guard near line 224 and the skip branch near line 673; `plugin-pin` is the block near line 304. The issue files them together and its criteria cover both. One plan gives one branch and one review; two would need #491 re-cut and a second issue for the other half.
**Options:**
- **One plan, one pull request (recommended).** Tasks ordered `ruleset-claims` first, then `plugin-pin`, then the documentation pages, each with its own tests, so a reviewer can read them apart commit by commit.
- **Two.** This plan keeps `ruleset-claims` and the pages the criteria name; I would file the `plugin-pin` half with `/codeo:issue` (which this container's role check may refuse, in which case it becomes a note for `/codeo:triage`).

**Answer:**
One pull request for both gaps. _(the engineer's words from the chat reply of 2026-12-20, entered here verbatim)_

### Q4 — #412 also changes `docs/configuration.md` (`glob:docs/configuration.md`). Proceed alongside it?

**Why it matters:** #412 (`fix/412-close-triage-scan-prune-plansdir`, assignee kbajpai, at `plan`, finished and waiting on `/codeo:implement`) lists `docs/configuration.md` in its footprint. This plan edits the `gate.mode` row (the sentence about the `ruleset` rows); #412's plan says it changes the `plansDir` / config-key wording. Its hunks are not written yet, so I judge by section: they look apart, in which case the two merge in either order and whichever merges second rebases the file. If they touch, the second to merge resolves a conflict by hand.
**Options:** proceed and coordinate (recommended) · sequence after #412 · re-scope.

**Answer:**
Proceed and coordinate. _(the engineer's words from the chat reply of 2026-12-20: "go ahead with your picks", taking the recommended option; entered here by the skill)_

### Q5 — #412 also changes `docs/skills.md` (`glob:docs/skills.md`). Proceed alongside it?

**Why it matters:** #412 (`fix/412-close-triage-scan-prune-plansdir`, assignee kbajpai, at `plan`, finished and waiting on `/codeo:implement`) lists `docs/skills.md` in its footprint. This plan edits the `doctor` section (the `plugin-pin` read and the local-mode rows); #412's plan says it changes its `/codeo:triage` section. Its hunks are not written yet, so I judge by section: they look apart, in which case the two merge in either order and whichever merges second rebases the file. If they touch, the second to merge resolves a conflict by hand.
**Options:** proceed and coordinate (recommended) · sequence after #412 · re-scope.

**Answer:**
Proceed and coordinate. _(the engineer's words from the chat reply of 2026-12-20: "go ahead with your picks", taking the recommended option; entered here by the skill)_

### Q6 — #412 also changes `docs/troubleshooting.md` (`glob:docs/troubleshooting.md`). Proceed alongside it?

**Why it matters:** #412 (`fix/412-close-triage-scan-prune-plansdir`, assignee kbajpai, at `plan`, finished and waiting on `/codeo:implement`) lists `docs/troubleshooting.md` in its footprint. This plan edits the `**plugin-pin.**`, `**ruleset-claims.**` and `**gate.**` entries; #412's plan says it changes its `prune.sh` and `triage` entries. Its hunks are not written yet, so I judge by section: they look apart, in which case the two merge in either order and whichever merges second rebases the file. If they touch, the second to merge resolves a conflict by hand.
**Options:** proceed and coordinate (recommended) · sequence after #412 · re-scope.

**Answer:**
Proceed and coordinate. _(the engineer's words from the chat reply of 2026-12-20: "go ahead with your picks", taking the recommended option; entered here by the skill)_

## Notes

- 2026-12-20 — **`plugin-pin` miss reproduced; cause known.** `codeo_version` (`lib/version.sh`) reads `$CODEO_PLUGIN_ROOT/.claude-plugin/plugin.json`, and `lib/env.sh` sets `CODEO_PLUGIN_ROOT` to the directory above the script that runs. The row never reads the installed-plugins file. With an installed-plugins file naming `codeo@codeo` at version `1.3.0` (`CODEO_PLUGINS_FILE=<file> bash scripts/doctor.sh`, checkout at `1.4.0`, `plugin.ref` `v1.4.0`) the direct run printed `ok plugin-pin: this plugin is 1.4.0, as plugin.ref pins`. This resolves what `init.md` left open at intake.
- 2026-12-20 — **Decided without a question (the issue leaves it to the plan):** the claims check stays in `scripts/doctor.sh` and is not moved into `tools/rulesets.sh`. `tools/rulesets.sh` is this repository's own tool and is not shipped with the plugin, so a check placed there would cover no other local-mode project; `doctor.sh` already holds the evaluation and its tests.
- 2026-12-20 — **For the draft:** the doctor tests isolate `HOME` but not `CLAUDE_CONFIG_DIR`, so once `plugin-pin` reads the installed-plugins file, `tests/fixtures/doctor-lib.sh` must point `CODEO_PLUGINS_FILE` at a scratch file by default, or the cases depend on the plugin installed on the machine that runs them.
- 2026-12-20 — **Pages the change moves** (beyond the three the criteria name, to be confirmed in the draft): `docs/release-checklist.md` step 5, `CONTRIBUTING.md`, `docs/configuration.md` (`gate.mode` row: "seven `ruleset` rows"), `docs/troubleshooting.md` (`plugin-pin`, `ruleset-claims`), `docs/skills.md`, `docs/setting-up.md`, the header comment of `scripts/doctor.sh`, `changelog.d/491.md`. `docs/gate.md` is named by the criteria but has no sentence about the `local`-mode ruleset rows today; the draft says what it gains.
- 2026-12-20 — **Other workflows in flight:** #412 (`fix/412-close-triage-scan-prune-plansdir`) and #441 (`fix/441-close-tools-pins-sh-check`), both kbajpai, both at `init` with plan questions open, no footprint yet and no changed files, so there is nothing to compare and no overlap question is raised now. The check is repeated against the written footprint.
- 2026-12-20 — The project sets no overlay for `plan-shape`, `proof-of-done` or `wiki-rules`, no invariants document, no shared environment and no `wiki` module.

- 2026-12-20 — agy ran on the draft (`plan-draft.md`, 28433 bytes, with the issue's acceptance criteria, 831 bytes; `repoContext` false, so nothing else was sent).

### agy review — 2026-12-20

Advisory. Summary: the draft covers all six criteria and keeps scope tight, with one blocking defect and two clarifications; all three were checked and applied to the draft.

- **blocking — `codeo_installed_version` printed `null` on no match** (Task 3 Step 3, Task 4 Step 4). Confirmed with `jq`: `[] | first | .version` gives `null`, which `jq -e` prints before exiting 1, so the `|| codeo_version` fallback would have captured `null` plus the tree's version and `plugin-pin` would say `cannot verify`. Applied: `| first | .version // empty` and an explicit `|| return 1`.
- **non-blocking — `rl` unset when `judge_claims` runs from the `local` branch** (Task 1 Step 2). Confirmed: `rl` is assigned at `scripts/doctor.sh:816`, inside the `github` branch. Applied: `judge_claims` assigns it itself.
- **non-blocking — the `pull_request` sub-case had no covering prefix** (Task 2 Step 3). Confirmed: the fixture's default prefixes do not cover `codeo-claim/**`, so the case would pass without testing anything. Applied: it sets `GH_PREFIXES="~ALL"`.

- 2026-12-20 — **Round 2 (send-back from qc.md round 1).** F1 (`tests/env-docs.test.sh` fails because `docs/troubleshooting.md` names the test seam `CODEO_PLUGINS_FILE`, which `tests/env-allow.tsv` lists as undocumented) is fixed in the page, not the allow-list, so the footprint gains only the round-2 plan file; every path the branch changed is already in `files:` (`overlap.sh --outside 491` printed nothing). No question was raised: the plan's own constraints settle the choice and the engineer approved the draft.
- 2026-12-20 — agy ran on the round-2 draft (`draft.md` 6112 bytes, `criteria.md` 831 bytes; `repoContext` false). Advisory; no blocking finding. Three non-blocking suggestions, all applied: run each task's proof before its commit; say what the deferred `docs/release-checklist.md` leftover is; account for Round 1's Task 9 in the numbering.


## Outcome

**Plan:** `docs/plans/2026-12-20-doctor-claims-under-local-installed-plugin-pin-491.md`, a scoped, executable plan (nine tasks, test-first, each with its own proof command), approved by the engineer and left unstaged. No reference doc: there is no standing architectural choice. Mermaid diagrams for both rows are in the plan.

**Decisions.**
- `ruleset-claims` is judged under a committed `gate.mode: local`; the other six rows stay `not checked` and the base branch's rules are still not read (the rulesets list is). The claims check stays in `scripts/doctor.sh`, not `tools/rulesets.sh`, which ships with no plugin (settled call).
- Q1: any unreadable rulesets answer fails the row, except GitHub's plan-unavailable 403 (`HTTP 403` plus `Upgrade to GitHub Pro or make this repository public to enable this feature`), which is `ok`; generic 403s fail. The exception is local-only. Rejected: fail on everything (a private Free repository would fail `doctor` forever); `unverified` on everything (hides a blocking ruleset behind a quiet `ok`).
- Q2: `plugin-pin` judges the installed plugin from the installed-plugins file (the project's own entry before the user's), same wording as `/codeo:doctor`, and falls back to the running tree when no `codeo` entry exists. Rejected: separate wording for the installed plugin; judging both.
- Q3: one plan, one pull request. Rejected: splitting `plugin-pin` into a second issue.
- Q4-Q6: proceed alongside #412 on `docs/configuration.md`, `docs/skills.md` and `docs/troubleshooting.md`; the sections differ.

**Intake question resolved.** The cause of the `plugin-pin` miss, left open in `init.md`: `codeo_version` reads the running tree's `plugin.json` and the row never reads the installed-plugins file. Reproduced with a fake installed `1.3.0` beside a `1.4.0` checkout.

**agy review.** Run on the draft; one blocking finding (`codeo_installed_version` printed `null` on no match) and two clarifications, all confirmed and applied (see Notes).

**Documentation the plan changes:** `docs/gate.md`, `docs/configuration.md`, `docs/troubleshooting.md`, `docs/skills.md`, `docs/setting-up.md`, `docs/release-checklist.md`, `CONTRIBUTING.md`, the header comments of `scripts/doctor.sh`, and `changelog.d/491.md`. No wiki page. `README.md` stays true and is not edited.



### Round 2

2026-12-20
(send-back from qc.md round 1)

**Plan:** `docs/plans/2026-12-20-doctor-claims-under-local-installed-plugin-pin-491-round-2.md`, a two-task documentation plan (Tasks 10 and 11, proved by `bash tests/run.sh env-docs doctor-3 readme quickstart` and `bash tests/run.sh doctor-3 readme`), approved by the engineer and left unstaged. Round 1's plan file stays as built. No reference doc.

**Decisions.** F1: `docs/troubleshooting.md`'s `plugin-pin` entry stops naming the test seam `CODEO_PLUGINS_FILE`; its row on `tests/env-allow.tsv` stays, as for every other test seam. Rejected: deleting the row, which would make the seam a documented setting and add a file this branch has no other reason to touch. F3's `docs/gate.md:76` wording ("rules", not "rulesets") is taken. Left out, with reasons in the plan's constraints: F4 (`"projectPath": null`, no writer), the other F3 wording leftovers (for `/codeo:triage`), and F2 (`review.test.sh` exit 127 from Claude's `rm` guard, not this branch's).

**agy review.** Run on the draft; three non-blocking suggestions, all applied (see Notes).

**Documentation the plan changes:** `docs/troubleshooting.md` and `docs/gate.md`. No wiki module or invariants document.

**Intake.** None resolved this round.

### Footprint

```
files:      scripts/doctor.sh, lib/version.sh, tests/doctor-3.test.sh, tests/doctor-2.test.sh, tests/version.test.sh, tests/fixtures/doctor-lib.sh, docs/gate.md, docs/configuration.md, docs/troubleshooting.md, docs/skills.md, docs/setting-up.md, docs/release-checklist.md, CONTRIBUTING.md, changelog.d/491.md, docs/plans/2026-12-20-doctor-claims-under-local-installed-plugin-pin-491.md, docs/plans/2026-12-20-doctor-claims-under-local-installed-plugin-pin-491-round-2.md
wiki:       none
exclusive:  none
sequenced:  beside #412 — docs/configuration.md, docs/skills.md, docs/troubleshooting.md, different sections of each (Q4, Q5, Q6)
```

## Log

- 2026-12-20 — Q1-Q3 raised · cost: codeo 1.4.0 · 2m · fable-5-2 115k in + 983k cached / 12k out · time: model 1m54s · tools 0m14s · network 0m04s · engineer 0m00s · idle 0m00s · wall 2m12s · on linux-x86_64
- 2026-12-20 — Q1-Q3 answered; draft written, agy review applied, awaiting approval · cost: codeo 1.4.0 · 26m · fable-5-2 120k in + 1.3M cached / 13k out · sonnet-5-5 170k in + 2.2M cached / 32k out · agy 21k in + 12k cached / 27k out (26k thinking, 3m01s, 1 run) · time: model 8m58s · tools 0m21s · network 2m08s · engineer 14m38s · idle 0m00s · wall 26m05s · on linux-x86_64
- 2026-12-20 — plan approved and written; Q4-Q6 raised (overlap with #412) · cost: codeo 1.4.0 · 54m · fable-5-2 120k in + 1.3M cached / 13k out · sonnet-5-5 176k in + 3.2M cached / 39k out · agy 21k in + 12k cached / 27k out (26k thinking, 3m01s, 1 run) · time: model 9m28s · tools 0m21s · network 2m19s · engineer 41m40s · idle 0m00s · wall 53m48s · on linux-x86_64
- 2026-12-20 — planned: docs/plans/2026-12-20-doctor-claims-under-local-installed-plugin-pin-491.md · cost: codeo 1.4.0 · 56m · fable-5-2 120k in + 1.3M cached / 13k out · sonnet-5-5 180k in + 3.8M cached / 43k out · agy 21k in + 12k cached / 27k out (26k thinking, 3m01s, 1 run) · time: model 9m51s · tools 0m21s · network 2m30s · engineer 43m19s · idle 0m00s · wall 56m01s · on linux-x86_64
- 2026-12-20 — planned (round 2): docs/plans/2026-12-20-doctor-claims-under-local-installed-plugin-pin-491-round-2.md · cost: codeo 1.4.0 · 20m · fable-5-2 195k in + 1.5M cached / 9k out · sonnet-5-5 42k in + 1.5M cached / 7k out · agy 14k in + 12k cached / 15k out (15k thinking, 1m42s, 1 run) · time: model 3m55s · tools 0m07s · network 0m04s · engineer 15m46s · idle 0m00s · wall 19m52s · on linux-x86_64
