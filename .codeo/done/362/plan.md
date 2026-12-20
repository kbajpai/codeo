# Issue #362 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/362 |
| Branch | `feat/362-spike-record-how-antigravity-agy` |
| Updated | 2026-12-19 |

## Where this stands

Exploration is done; nothing is drafted. This container has a signed-in `agy` 1.6.1 (`agy usage` exits 0) and `claude` 2.1.353, with `jq`, `timeout` and `python3`; `gtimeout` and the `sqlite3` command are absent. The capture can therefore run here. Q1-Q6 decide the time-box, what the plugin probes install, what happens when an isolated `HOME` cannot sign in, the one probe that needs the engineer at a terminal, how the capture is split, and whether `docs/review-engine.md` changes. The draft waits for them.

## Questions

### Q1 — Is the time-box one working session, and does "session" mean one `/codeo:implement` run?

**Why it matters:** the issue left this open. With a box, the plan orders tasks by the issue's priority (1 plugins, 2 hooks, 3 plugin-root variable, 4 skills and subagent models, 5 transcripts, 6 `claude -p`) and gives every task a rule: a probe that fails or times out twice is written down as `not recorded — <reason>` and the task moves on. Without a box, the plan has no such rule and a stubborn probe (a plugin install that will not sign in, say) holds the rest up.
**Options:** one `/codeo:implement` run, two attempts per probe, then `not recorded` (my recommendation) · the same, with a different attempt count or a wall-clock limit you name · no box: every item is recorded or the workflow stops and asks.

**Answer:**
Yes: one /codeo:implement run, in the issue's priority order, with two attempts per probe before recording not recorded — <reason> and moving on.

### Q2 — What may the plugin and skill probes install: only a throwaway probe plugin, or also the real `superpowers`?

**Why it matters:** the acceptance criteria say the capture sends no repository content. Items 1 to 3 can be answered with a small probe plugin the script generates in a temporary directory (both manifests, one hook that dumps its stdin and environment, one skill with Claude-only frontmatter), so nothing of codeo is sent. Item 4 asks how `superpowers` itself installs and loads under `agy`; recording that means installing the real, public `superpowers` under the isolated `HOME`, and its skill text then reaches Google as model context. It is third-party public text, not this repository's, but it is more than "short probe prompts". If you say no, the plan records item 4's `superpowers` line from `agy plugin validate` and `agy plugin import` output alone (no model call) and marks loading as `not recorded`. Also found: `agy plugin install --help` answers `install target must be a directory`, so git-tag pinning will probably come out as "not possible natively"; the probe will record the exact output.
**Options:** probe plugin for items 1 to 3, and the real `superpowers` for item 4 under the isolated `HOME` (my recommendation) · probe plugin only; `superpowers` by `validate`/`import` output, loading `not recorded` · also install codeo itself from this checkout (I advise against it: that sends repository content).

**Answer:**
Probe plugin for items 1–3, and the real public superpowers for item 4 under the isolated HOME. Do not install codeo from this checkout.

### Q3 — When `agy` under a temporary `HOME` cannot sign in with a copied token, what happens to the global-install probes?

**Why it matters:** `agy plugin install` writes to `~/.gemini/config/config.json` (its only key today is `plugins`). The plan's first probe copies `~/.gemini/antigravity-cli/antigravity-oauth-token-unified*` into a `mktemp -d` `HOME`, runs `agy usage` there, and deletes the copy at exit; the token never enters a fixture. If that works, every global probe runs in the temporary `HOME`. If it does not, either the global-install lines are marked `not recorded — HOME isolation does not carry the sign-in` and only workspace-level probes (`<workspace>/.agents/`) run, or the script works on the real `~/.gemini/config/` with a backup and restore. The second breaks the acceptance criterion as written, so the plan would need your say-so and the findings would state it.
**Options:** mark them `not recorded` and run workspace-level probes only (my recommendation; it keeps the criterion) · back up and restore the real `~/.gemini/config/` in this container (a container whose `~/.gemini` is not on a volume) · do not copy the token at all; workspace-level probes only from the start.

**Answer:**
Mark model-backed global-install probes as not recorded — HOME isolation does not carry the sign-in and run workspace-level probes only (preserving the isolation criterion). If offline CLI commands (agy plugin validate/import/install) still work under the temporary HOME without sign-in, record their output there too.

### Q4 — Item 5's engineer-wait shape: will you do one short interactive `agy` capture, or is it marked not recordable?

**Why it matters:** `--print` has no engineer wait, so that part of the transcript shape can only come from the terminal UI. With a yes, the plan gets one task marked for you: run one command in `codeo shell 362`, type two fixed prompts with a pause between them, quit; the script then reads the new conversation file and records field names only (no content). With a no, the findings line reads `not recordable via --print` and the `agy` transcripts recommendation is made without it. The Antigravity App (as opposed to the CLI) is not in this container either way, so its transcript location is recorded as `not recorded — no App in the issue container` unless you want a host task for it.
**Options:** yes, one interactive capture in the container; App not recorded (my recommendation) · no interactive capture; both marked not recordable · interactive capture and an App capture on your host (the plan then asks which shell you use there).

**Answer:**
Yes, one short interactive capture in the container; leave the Antigravity App as not recorded — no App in the issue container. (Swap to "No interactive capture; mark both not recordable" if you prefer an unattended implement run.)

### Q5 — One capture script with a sub-command per item, and a test file of its own?

**Why it matters:** the acceptance criteria say "the capture script". I would write `tests/fixtures/agy/spike-capture.sh <plugins|hooks|env|skills|transcripts|claude|all>`, as `boundary-canary.sh <candidate>` does, writing one `spike-<item>-result.txt` (`key: value` lines, with `agy-version:`, `claude-version:` where used, `date:` and `status: recorded | not-recorded — <reason>`) plus reduced JSON samples of hook stdin and of the `claude -p` answer. The shape tests would go in a new `tests/agy-spike-fixtures.test.sh`, not into `tests/agy-fixtures.test.sh`: #342 (`feat/342-run-agy-throwaway-second-os`, kbajpai, at `plan` with open questions, no footprint yet) will very likely edit that file and `tests/fixtures/agy/README.md`, and a separate file leaves only README table rows to merge. The alternative, six scripts in the style of `cache.sh` and `paths.sh`, repeats the sign-in check, the tool check and the cleanup six times.
**Options:** one script with sub-commands and a new test file (my recommendation) · one script, tests added to `tests/agy-fixtures.test.sh` · one script per item.

**Answer:**
Yes: one capture script (tests/fixtures/agy/spike-capture.sh <item|all>) and a separate tests/agy-spike-fixtures.test.sh to avoid colliding with #342.

Note on the SQLite/Python call in Notes: per CONTRIBUTING.md ("Committed code stays plain bash"), prefer sqlite3 when present, use python3 only as an optional fallback in spike-capture.sh (recording not-recorded if neither is available), and keep tests/agy-spike-fixtures.test.sh strictly plain bash with no Python dependency.

### Q6 — Does `docs/review-engine.md` change in this pull request?

**Why it matters:** its Deferred work section says of "agy running whole skills" that the launch command and the writer rule are unsettled, and its Limits cite the #325 findings. The spike changes no behaviour, so strictly no page becomes wrong. I would still add one sentence to that bullet pointing at the new findings document, and the rows and a `## The spike capture` section in `tests/fixtures/agy/README.md`; `README.md` row edits are needed whatever you answer. A yes adds one documentation task and a `changelog.d` fragment if the project wants one for a docs-and-fixtures change; a no means Global Constraints says "moves no page under `docs/` other than the findings document".
**Options:** one pointer sentence in Deferred work (my recommendation) · no change to `docs/review-engine.md` · rewrite the Deferred work bullet from the findings (I advise against it: the recommendations are for the on-hold issues to act on).

**Answer:**
Add one pointer sentence in docs/review-engine.md (Deferred work) linking the new findings document, plus the rows and capture section in tests/fixtures/agy/README.md. No changelog.d fragment is needed for a spike (or add one only if the project convention requires it for docs-only PRs).

### Q7 — Overlap with #342 on `glob:tests/fixtures/agy/**`: proceed, sequence or re-scope?

#342 (branch `feat/342-run-agy-throwaway-second-os`, assignee kbajpai, step `plan`) lists `tests/fixtures/agy/**` in its footprint, and so does this plan. The files here are new (`spike-*`, plus rows in `README.md`); #342 also lists `tests/agy-fixtures.test.sh`, which this plan does not touch (Q5). The only real collision is `tests/fixtures/agy/README.md`, where both add table rows.

**Why it matters:** *proceed and coordinate* costs a possible trivial rebase of README rows for whichever merges second. *Sequence after #342* delays the spike until #342 merges. *Re-scope* would move the new README rows into the findings document only, leaving `README.md` untouched here, at the price of the fixtures being undescribed in their own directory.
**Options:** proceed and coordinate (my recommendation) · sequence after #342 · re-scope.

**Answer:**
Proceed & Coordinate

### Q8 — Overlap with #342 on `glob:docs/review-engine.md`: proceed, sequence or re-scope?

#342 (branch `feat/342-run-agy-throwaway-second-os`, assignee kbajpai, step `plan`) lists `docs/review-engine.md`, and this plan adds one pointer sentence to its Deferred work bullet on "agy running whole skills".

**Why it matters:** one added sentence in a different bullet from the one #342 is likely to edit (its Limits and boundary bullets) merges cleanly in all likelihood. *Re-scope* would drop the sentence and rely on the findings document being found by name; Q6 chose to add it.
**Options:** proceed and coordinate (my recommendation) · sequence after #342 · re-scope.

**Answer:**
Proceed & Coordinate

## Notes

- Calls made without a question, to be corrected in an answer if wrong: one pull request; the output is a plan `docs/plans/2026-12-19-agy-plugins-hooks-transcripts-spike-362.md` and, written by `/codeo:implement`, a findings document `docs/plans/2026-12-19-agy-plugins-hooks-transcripts-spike-362-findings.md` in the shape of the #325 findings (status banner, Contents, one line per assumption: confirmed · different · not possible, a Provenance section, a recommendation per on-hold item); every fixture records the `agy --version` and `claude --version` it saw and the date, never a range; a probe that timed out or failed is `not-recorded`, never a negative result; transcripts are read with `python3`'s `sqlite3` module if they are SQLite, since the `sqlite3` command is not installed; the `claude -p` probes are one short signed-in run and one run under an empty `HOME` with `timeout`, both from a scratch directory outside the repository.
- In flight beside this: #342, #392 and #428, all at `init` with no footprint and no changed files, so there is nothing to compare yet. #342 is the likeliest to touch `tests/fixtures/agy/` (Q5).
- The `engineering` plugin's `system-design` and `architecture` skills are listed here; the spike decides no architecture, so the plan is not expected to use them.

## Outcome

| | |
|---|---|
| Plan | `docs/plans/2026-12-19-agy-plugins-hooks-transcripts-spike-362.md` (unstaged, approved 2026-12-19) |
| Shape | an executable plan under `docs/plans/`; the findings document is a task output, not a separate reference doc |
| Tasks | 10: script skeleton and hygiene, items 1-6 in priority order, `all`, the engineer's interactive capture (Task 9), findings/README/pointer/changelog |

**Decisions.** One `/codeo:implement` run is the time-box, with two attempts per probe before `not-recorded` (Q1). A generated probe plugin serves items 1-3 and the public `superpowers` is installed under a temporary `HOME` for item 4; codeo itself is never installed (Q2). Global-install probes run under a temporary `HOME` with a copied token, and fall back to workspace-level and offline probes when the sign-in does not carry (Q3). One interactive capture in the container, the App not recorded (Q4). One script `spike-capture.sh <item|all>` and a separate `tests/agy-spike-fixtures.test.sh` (Q5). One pointer sentence in `docs/review-engine.md`, README rows and a `changelog.d/362.md` fragment (Q6). Overlap with #342 on `tests/fixtures/agy/**` and `docs/review-engine.md`: proceed and coordinate (Q7, Q8).

**Rejected.** One script per item; tests inside `agy-fixtures.test.sh`; global probes against the real `~/.gemini/config/` with a backup; installing codeo under `agy`; rewriting the Deferred work bullet from the findings.

**Documentation moved.** `docs/review-engine.md` (Deferred work, one sentence), `tests/fixtures/agy/README.md` (rows and `## The spike capture`), the findings document, `changelog.d/362.md`. No wiki page.

**Intake questions resolved.** The spike's time-box (one `/codeo:implement` run) and the per-fixture version rule (exact `agy --version` and `claude --version` and the date, no range).

### Footprint

```
files:      tests/fixtures/agy/spike-*, tests/fixtures/agy/README.md, tests/agy-spike-fixtures.test.sh, docs/plans/2026-12-19-agy-plugins-hooks-transcripts-spike-362.md, docs/plans/2026-12-19-agy-plugins-hooks-transcripts-spike-362-findings.md, docs/review-engine.md, changelog.d/362.md
wiki:       none
exclusive:  none
sequenced:  beside #342 — tests/fixtures/agy/** (README.md rows) (Q7); beside #342 — docs/review-engine.md (one sentence in Deferred work) (Q8)
```

## Log

- 2026-12-19 — Q1-Q6 raised · cost: codeo 1.4.0 · 2m · fable-5-2 97k in + 921k cached / 10k out · time: model 1m42s · tools 0m11s · network 0m00s · engineer 0m00s · idle 0m00s · wall 1m53s · on linux-x86_64
- 2026-12-19 — plan drafted and approved; Q7-Q8 raised (overlap with #342) · cost: codeo 1.4.0 · 59m · fable-5-2 101k in + 1M cached / 11k out · sonnet-5-5 139k in + 1.4M cached / 28k out · time: model 5m02s · tools 0m22s · network 0m08s · engineer 53m09s · idle 0m00s · wall 58m41s · on linux-x86_64
- 2026-12-19 — planned: docs/plans/2026-12-19-agy-plugins-hooks-transcripts-spike-362.md · cost: codeo 1.4.0 · 64m · fable-5-2 101k in + 1M cached / 11k out · sonnet-5-5 141k in + 1.9M cached / 31k out · time: model 5m21s · tools 0m22s · network 0m16s · engineer 58m11s · idle 0m00s · wall 64m10s · on linux-x86_64
