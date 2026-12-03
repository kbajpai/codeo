# Issue #272 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/272 |
| Branch | `feat/272-check-tools-project-declares-present` |
| Updated | 2026-12-03 |

## Where this stands

Round 1, complete. All eight questions are answered, the plan is written to `docs/plans/2026-12-03-declared-tools-272.md` (unstaged, awaiting your commit) and the outcome is below. Next: commit the plan, then `/codeo:implement`.

What the code says today, in short:

- `lib/config-keys.tsv` is the table doctor's `config-keys` check reads, and the header of `lib/env.sh` lists the same keys. A new `tools` key goes into both (`tools` and `tools.[]`).
- `.devcontainer/scripts/devcontainer-start.sh` is a managed script (`codeo-template: 1`), copied as it is into projects; it already reads `.codeo/config.json` with `jq` and collects `add_todo` lines. It also runs inside an sbx sandbox, which does not get the Dockerfile's toolchain section.
- `scripts/doctor.sh` runs wherever `/codeo:doctor` is run, a host included. Its `suites` and `deps` checks already use `command -v`.
- #271 (planned, not built) adds its own block to the same two scripts and prints no doctor row outside a container or in a sandbox.

Calls I will make unless an answer says otherwise:

- The check is written inline in both scripts (one `jq` read and a `command -v` loop each), not as a shared managed script: `doctor.sh` must work in a project with no `.devcontainer/`, and the start script must work before the plugin is installed.
- One TODO per missing tool, as the criterion says; doctor names all missing tools on its one `tools` row. Both give the same fix: add the tool to the "Project toolchain" section of `.devcontainer/Dockerfile` and rebuild the container, or remove it from `tools` in `.codeo/config.json`.
- A `tools` value that is not an array of non-empty strings fails doctor's `tools` row and names the bad entry; the start script skips such entries and checks the rest.
- The plan is one pull request, shaped like `docs/plans/2026-12-03-image-dockerfile-drift-271.md`, with no separate reference doc.

## Questions

### Q1 — Where is the list checked: only in a dev container, or wherever the scripts run?

**Why it matters:** the issue calls the list "the command names its dev container must provide", but `/codeo:doctor` also runs on a host and in an sbx sandbox, and the start script runs in a sandbox too. The answer decides whether a host without `shellcheck` fails doctor, whether a sandbox prints a TODO on every start, and whether both scripts need the container and sandbox-marker tests #271 uses.
**Options:**
- **(a) only in a dev container (recommended).** The start script skips the check when the sandbox marker is present; doctor prints no `tools` row outside a container (`/.dockerenv` or `/run/.containerenv`) or in a sandbox. The fix named (the Dockerfile's toolchain section, then a rebuild) is true only there, and it is the rule #271 chose for its `image` row.
- **(b) wherever the scripts run.** Simplest code, and a missing tool is reported on a host and in a sandbox as well, where the Dockerfile fix does not apply, so the text would name only the tool and the list.
- **(c) in a dev container and in a sandbox, not on a host.** A sandbox then reports every tool Docker's pinned image lacks on every start, with nothing the project can change but the list.

**Answer:**
Go with the recommended option (engineer, in conversation: "Go with your picks").

### Q2 — With a list and every tool present, does doctor print an `ok tools` row?

**Why it matters:** the criterion says "with all tools present, or no list, neither reports anything". Read literally, doctor prints no row at all when the tools resolve; every other doctor check prints an `ok` row when it passes, and #271 read the same sentence as "reports no problem".
**Options:**
- **an `ok tools: <n> declared, all resolve` row when a list exists and all resolve; no row when there is no list (recommended).** It matches `priority-labels` and `containers`, which appear only when configured, and shows the check ran.
- **no row unless a tool is missing.**

**Answer:**
Go with the recommended option (engineer, in conversation: "Go with your picks").

### Q3 — #271 overlaps on eight paths. Proceed beside it, sequence after it, or re-scope?

**Why it matters:** #271 is on `feat/271-detect-when-dev-container-s`, assignee kbajpai, step plan (finished, waits for `/codeo:implement`). Both plans add a new block to the same two scripts and raise `devcontainer-start.sh` from `codeo-template: 1` to 2. The overlapping paths: `.devcontainer/scripts/devcontainer-start.sh`, `scripts/doctor.sh`, `templates/containers.manifest`, `tests/devcontainer.test.sh`, `tests/doctor.test.sh`, `.devcontainer/README.md`, `docs/container-templates.md`, `docs/troubleshooting.md`.
**Options:**
- **proceed and coordinate (recommended).** The additions are separate blocks; whichever merges second rebases and re-runs `bash scripts/containers.sh --stamp`, which sets the stamp to 3 and rewrites the manifest. This is the rule #271 already recorded for #201 and #262.
- **sequence after #271.** This plan waits for #271 to merge, then builds on its container and sandbox tests in doctor (useful with Q1 (a)) and could name the same `codeo home --rebuild` / `codeo issue <N> --rebuild` fix its `image-check.sh` computes.
- **re-scope.** Nothing here can be dropped without dropping a criterion.

**Answer:**
Go with the recommended option (engineer, in conversation: "Go with your picks").

### Q4 — #201 overlaps on nine paths. Proceed beside it, sequence after it, or re-scope?

**Why it matters:** #201 is on `feat/201-add-server-side-backstop-issue`, assignee kbajpai, step qc (round 1 sent back to `/codeo:implement`). Both add a config key and a doctor check. The overlapping paths: `scripts/doctor.sh`, `lib/config-keys.tsv`, `lib/env.sh`, `templates/containers.manifest`, `tests/doctor.test.sh`, `tests/devcontainer.test.sh`, `docs/configuration.md`, `docs/troubleshooting.md`, `docs/container-templates.md`.
**Options:**
- **proceed and coordinate (recommended).** New lines and new blocks on each side; the second to merge rebases, re-runs `--stamp`, and corrects the count of doctor entries in `docs/troubleshooting.md`.
- **sequence after #201.**
- **re-scope.** As in Q3, nothing can be dropped.

**Answer:**
Go with the recommended option (engineer, in conversation: "Go with your picks").

### Q5 — #262 overlaps on three paths. Proceed beside it, sequence after it, or re-scope?

**Why it matters:** #262 is on `feat/262-add-codeo-update-dry-run`, assignee kbajpai, step qc (round 2 sent back to `/codeo:plan`). The overlapping paths: `templates/containers.manifest`, `.devcontainer/README.md`, `docs/container-templates.md`.
**Options:**
- **proceed and coordinate (recommended).** Different manifest lines and different paragraphs; the second to merge re-runs `--stamp`.
- **sequence after #262.**
- **re-scope.**

**Answer:**
Go with the recommended option (engineer, in conversation: "Go with your picks").

### Q6 — #271 overlaps on `glob:.devcontainer/README.md`, `glob:.devcontainer/scripts/devcontainer-start.sh`, `glob:docs/container-templates.md`, `glob:docs/troubleshooting.md`, `glob:scripts/doctor.sh`, `glob:templates/containers.manifest`, `glob:tests/devcontainer.test.sh` and `glob:tests/doctor.test.sh`. Proceed, sequence, or re-scope?

**Why it matters:** #271 is on `feat/271-detect-when-dev-container-s`, assignee kbajpai, step plan (finished, waits for `/codeo:implement`). It adds its own blocks to the same eight files and raises `devcontainer-start.sh`'s stamp too. This is the same overlap Q3 settled, restated in the form `overlap.sh` matches; the answer fixes the `sequenced:` clause.
**Options:** *proceed and coordinate* (recommended; new blocks on each side, the second to merge rebases and re-runs `containers.sh --stamp`) · *sequence after #271* · *re-scope*.

**Answer:**
Proceed and coordinate (engineer, in conversation: "Proceed & Coordinate").

### Q7 — #201 overlaps on `glob:docs/configuration.md`, `glob:docs/container-templates.md`, `glob:docs/troubleshooting.md`, `glob:lib/config-keys.tsv`, `glob:lib/env.sh`, `glob:scripts/doctor.sh`, `glob:templates/containers.manifest`, `glob:tests/devcontainer.test.sh` and `glob:tests/doctor.test.sh`. Proceed, sequence, or re-scope?

**Why it matters:** #201 is on `feat/201-add-server-side-backstop-issue`, assignee kbajpai, step qc (round 1 sent back to `/codeo:implement`). It also adds a config key and a doctor check, so the key table and doctor's check list get lines from both. Same overlap as Q4; the answer fixes the `sequenced:` clause.
**Options:** *proceed and coordinate* (recommended; the second to merge rebases, re-runs `--stamp` and corrects the doctor entry count in `docs/troubleshooting.md`) · *sequence after #201* · *re-scope*.

**Answer:**
Proceed and coordinate (engineer, in conversation: "Proceed & Coordinate").

### Q8 — #262 overlaps on `glob:.devcontainer/README.md`, `glob:docs/container-templates.md` and `glob:templates/containers.manifest`. Proceed, sequence, or re-scope?

**Why it matters:** #262 is on `feat/262-add-codeo-update-dry-run`, assignee kbajpai, step qc (round 2 sent back to `/codeo:plan`). The three files are touched on different lines. Same overlap as Q5; the answer fixes the `sequenced:` clause.
**Options:** *proceed and coordinate* (recommended; the second to merge re-runs `--stamp`) · *sequence after #262* · *re-scope*.

**Answer:**
Proceed and coordinate (engineer, in conversation: "Proceed & Coordinate").

## Notes

None.

## Outcome

| | |
|---|---|
| Plan | `docs/plans/2026-12-03-declared-tools-272.md` |
| Shape | an executable plan under `docs/plans/`, six tasks; no separate reference doc |

**Decisions** (all the engineer's, "go with your picks"; the overlap answers "Proceed & Coordinate"):

- **Where checked (Q1):** only in a dev container. The start script skips a sandbox (marker present); doctor prints no `tools` row on a host or in a sandbox. *Rejected:* everywhere the scripts run; container plus sandbox.
- **Doctor row (Q2):** `ok tools: <n> declared, all resolve` when a list exists and all resolve; no row with no list or an empty one. *Rejected:* no row unless a tool is missing.
- **Overlaps (Q3-Q8):** proceed and coordinate with #271, #201 and #262; the second to merge rebases and re-runs `containers.sh --stamp`. *Rejected:* sequencing after any of them; re-scoping.
- **Built as:** the check inline in `devcontainer-start.sh` and `doctor.sh`, not a shared script. *Rejected:* a managed `tools-check.sh`, since doctor must work with no `.devcontainer/` and the start script runs before the plugin is installed.
- **Intake questions resolved here:** none; `init.md` left none open.

**Documentation the plan changes:** `docs/configuration.md` (the `tools` row and doctor's check list), `docs/troubleshooting.md` (the `tools` check, entry count 15 → 16), `docs/container-templates.md` (the list is a second place to update), `.devcontainer/README.md` (the start script's new TODO), plus `changelog.d/272.md`.

### Footprint

```
files:      lib/config-keys.tsv, lib/env.sh, .devcontainer/scripts/devcontainer-start.sh, scripts/doctor.sh, .codeo/config.json, templates/containers.manifest, tests/devcontainer.test.sh, tests/doctor.test.sh, docs/configuration.md, docs/troubleshooting.md, docs/container-templates.md, .devcontainer/README.md, changelog.d/272.md, docs/plans/2026-12-03-declared-tools-272.md
wiki:       none
exclusive:  none
sequenced:  beside #271 — devcontainer-start.sh, doctor.sh, the manifest, both test files, .devcontainer/README.md, docs/container-templates.md and docs/troubleshooting.md, new blocks; the second to merge rebases and re-runs containers.sh --stamp (Q3, Q6); beside #201 — doctor.sh, lib/config-keys.tsv, lib/env.sh, the manifest, both test files and three docs, new lines and blocks; same rule (Q4, Q7); beside #262 — the manifest, .devcontainer/README.md and docs/container-templates.md, different lines; same rule (Q5, Q8)
```

## Log

- 2026-12-03 — Q1-Q5 raised · cost: codeo 1.0.14 · 2m · fable-5-2 92k in + 735k cached / 7k out
- 2026-12-03 — approved at the review gate; plan written; Q6-Q8 raised (overlap.sh tokens) · cost: codeo 1.0.14 · 6m · sonnet-5-5 127k in + 1M cached / 13k out
- 2026-12-03 — planned: docs/plans/2026-12-03-declared-tools-272.md · cost: codeo 1.0.14 · 7m · sonnet-5-5 132k in + 1.5M cached / 16k out
