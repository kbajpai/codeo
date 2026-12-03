# Issue #272 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/272 |
| Branch | `feat/272-check-tools-project-declares-present` |
| Updated | 2026-12-03 |

## Where this stands

Round 1, complete. Q1-Q2 (overlaps on `tests/readme.test.sh` with #201 and #271) are answered: proceed and coordinate. The pass found no blocking finding; the verdict is clear and the change goes to `/codeo:close`. Five non-blocking findings are recorded in the round.

## Questions

### Q1 — #201 overlaps on `tests/readme.test.sh`. Proceed, sequence, or re-scope?

**Why it matters:** #201 is on `feat/201-add-server-side-backstop-issue`, assignee kbajpai, step qc (working). This branch edits the hand-kept `known_keys` and `doctor_checks` lists in `tests/readme.test.sh` and the "fifteen" count; #201 adds a config key and a doctor check too, so it edits the same lines. The second to merge gets a textual conflict on those lines (both sides add one word to the same list, and both move the count). The answer is recorded in this round and tells `/codeo:close` how to handle the merge.
**Options:** *proceed and coordinate* (recommended: whichever merges second resolves by keeping both additions and taking the higher count, "sixteen" or "seventeen") · *sequence after #201* · *re-scope* (no part of the change can be dropped: the plan's own Task 5 proof, `bash tests/run.sh readme`, fails without the edit).

**Answer:**
Proceed and coordinate (engineer, in conversation: "Proceed & coordinate both").

### Q2 — #271 overlaps on `tests/readme.test.sh`. Proceed, sequence, or re-scope?

**Why it matters:** #271 is on `feat/271-detect-when-dev-container-s`, assignee kbajpai, step qc (working). It adds an `image` doctor check and so edits `doctor_checks` and the count in `tests/readme.test.sh` as well. Same conflict shape as Q1.
**Options:** *proceed and coordinate* (recommended, same rule as Q1) · *sequence after #271* · *re-scope* (as Q1, nothing can be dropped).

**Answer:**
Proceed and coordinate (engineer, in conversation: "Proceed & coordinate both").

## Notes

- Step 2: `sync-main.sh --abort-on-conflict` exit 0 — `sync-main: merged origin/main (1 commit(s))`; also changed on main: `.devcontainer/README.md`, `docs/container-templates.md`, `templates/containers.manifest` (to re-check against this branch at grading). Base after the sync: `0d9a668`.
- Step 2: `overlap.sh 272` printed `201	tests/readme.test.sh` and `271	tests/readme.test.sh`, exit 0.
- Step 2: `scope.sh origin/main HEAD` printed `suite.shell=true` (exit 0).

## Outcome

### Round 1 — 2026-12-03

Graded base: 0d9a668f919dd079c7f3620aada28e933012029a
Behind: merged 1 commit(s) from origin/main before grading

Also changed on main (#262, `0d9a668`): `.devcontainer/README.md`, `docs/container-templates.md`, `templates/containers.manifest`. Re-checked against this branch: this branch's additions to those three files sit in different places, the merge was clean, and `scripts/containers.sh --check` and `tests/template-manifest.test.sh` pass on the merged tree.

**Scope.** `scope.sh origin/main HEAD`: `suite.shell=true` (unclassified paths: `.codeo/272/*`, `.codeo/config.json`, `changelog.d/272.md`, `templates/containers.manifest`). No environment is configured, so there is no `deploy=` line and step 9 does not apply.

**Build.** The `shell` suite's build command is `true`: exit 0.

**Tests.** `bash tests/run.sh` (the `shell` suite's test command, whole): `all cases passed`, exit 0.

**Criteria**

| Criterion | Verdict | Settled by |
|---|---|---|
| A `tools` list in `.codeo/config.json` is read, and doctor's config-keys check accepts the key | met | `lib/config-keys.tsv` lines 31-32 (`tools`, `tools.[]`); `tests/doctor.test.sh` `doctor_config_keys_accepts_tools`; `bash scripts/doctor.sh` here prints `ok config-keys: every key is known` with `tools` in the config |
| `devcontainer-start.sh` prints a TODO line for each listed tool that `command -v` cannot find, naming the tool | met | `.devcontainer/scripts/devcontainer-start.sh` step 3a-tools; `tests/devcontainer.test.sh` `start_lists_a_todo_for_each_missing_tool_naming_it` |
| `/codeo:doctor` reports the same tools as a failure | met | `scripts/doctor.sh` `tools` block; `tests/doctor.test.sh` `doctor_tools_fails_naming_every_missing_tool`; run here: `fail tools: not installed in this container: python3; add each to the Project toolchain section of .devcontainer/Dockerfile and rebuild the container, or remove it from tools in .codeo/config.json` |
| With all tools present, or no list, neither reports anything | met | `doctor_tools_is_ok_when_all_resolve` (an `ok tools` row, the plan's Q2 reading: nothing wrong is reported), `doctor_tools_prints_no_row_without_a_list`, `start_says_nothing_when_every_tool_resolves`, `start_says_nothing_without_a_tools_list` |
| codeo's own `config.json` lists `shellcheck` and `python3` | met | `.codeo/config.json` `"tools": ["shellcheck","python3"]` (`jq -c .tools` printed it) |

**Documentation check.** `docs/configuration.md` (the `tools` row and doctor's check list), `docs/troubleshooting.md` (the `tools` entry, 16 entries), `docs/container-templates.md` (the second place to update) and `.devcontainer/README.md` describe what the code does; the exact `ok` and `fail` strings quoted match `scripts/doctor.sh`. No page prose carries an issue number or "now". One page was missed (F1). No `wiki` module, no overlay rules (`invariants-extra`, `wiki-rules` exit 3). `overlap.sh --outside 272` printed `tests/readme.test.sh` (F5).

**Independent review** (opus, handed the criteria only): no Critical or Important findings; all five criteria met; four Minor findings, F1-F4 below. Its declined-to-judge lines (the `ok tools` row, host and sandbox skipping, any container counting as a dev container, names starting `-`) are the plan's Q1-Q2 decisions or outside the spec.

**Findings**

- F1 — non-blocking, the plan's. `docs/skills.md:320` says doctor "runs thirteen checks … plus two that print only in some projects" (`priority-labels`, `containers`); there are now three, and `tools` is not listed. The plan named no page for it.
- F2 — non-blocking, `/codeo:implement`'s. `.devcontainer/scripts/devcontainer-start.sh:283-287`: a string entry with an embedded newline (`"sh\nnosuchtool"`) is read as two lines, so the TODO names `nosuchtool`, which the user never wrote; doctor reports that entry as not a command name. Reproduced: the `jq` filter prints `sh` and `nosuchtool` on separate lines.
- F3 — non-blocking, `/codeo:implement`'s. `docs/container-templates.md` (the new paragraph) says "when the two disagree" container start prints a TODO and doctor fails; only a name in `tools` that the image lacks is reported, and a package added to the Dockerfile but not listed in `tools` triggers nothing.
- F4 — non-blocking, `/codeo:implement`'s. `scripts/doctor.sh:312`: for an empty-string entry the message ends `not a command name: ` with no entry shown.
- F5 — non-blocking, the plan's. The branch changed `tests/readme.test.sh`, outside the plan's footprint. The work needs it (its hand-kept key and doctor-check lists reject `tools` and the sixteenth check), so the footprint omitted it; the overlaps with #201 and #271 on it were answered *proceed and coordinate* (Q1, Q2), and whichever merges later keeps every addition and takes the higher count. First-round plan, so not blocking by rule.

No issue was filed for this pass. F1-F5 are recorded for `/codeo:triage` after the dossier is archived.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-03 — Q1-Q2 raised (overlap on tests/readme.test.sh) · cost: codeo 1.0.14 · 1m · opus-5-5 230k in + 526k cached / 3k out
- 2026-12-03 — graded round 1: clear, 5 non-blocking findings · cost: codeo 1.0.14 · 8m · opus-5-5 95k in + 3.6M cached / 14k out · sonnet-5-5 261k in + 873k cached / 5k out
