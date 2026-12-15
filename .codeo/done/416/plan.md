# Issue #416 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/416 |
| Branch | `feat/416-improve-codeo-meta-pool-role` |
| Updated | 2026-12-15 |

## Where this stands

Round 2 is complete: Q6 is answered (proceed and coordinate) and the round-2 plan is written to `docs/plans/2026-12-15-improve-codeo-meta-416-round-2.md`. Next step is `/codeo:implement`.

## Questions

### Q1 — Does `/codeo:meta` move to `model: haiku`, with the closing block written into the skill?

**Why it matters:** left open at intake. Today the skill runs on `sonnet` and must read `docs/handoff.md` (about 770 lines) to print a closing block whose next goal is "nothing further". #417 settled the same question for `/codeo:doctor` (its Q2, option (a)) and said `/codeo:meta` should be aligned with it. The answer decides the skill's text, the model line `tests/meta-skill.test.sh` pins (`model: sonnet`, and the `Read tool` line), and whether `tests/closing-block.test.sh` gains `meta` beside `doctor` in its "writes the block out itself" checks.
**Options:**
- **(a) `haiku`; the block's three labels written in the skill with meta's fixed next goal; `docs/handoff.md → Closing block` stays as a pointer that is "not to be read" (recommended).** The same form `skills/doctor/SKILL.md` has now. The skill only relays the script's output, so nothing needs the larger model. `tests/meta-skill.test.sh` pins `model: haiku` and the absence of `Read the template`; `tests/closing-block.test.sh` checks meta's labels as it checks doctor's.
- **(b) Stay on `sonnet`, block inlined as in (a).** Removes the large read and keeps the model; costs more per run for a relay job, and the two relay skills then differ for no stated reason.

**Answer:**
(a) `haiku`; the closing block's three labels and meta's fixed next goal written into the skill, with the `docs/handoff.md → Closing block` pointer kept as "not to be read", matching `skills/doctor/SKILL.md`.

### Q2 — Is the live context a second table under the host snapshot, or more rows in the one table?

**Why it matters:** left open at intake. The live facts (cgroup memory and CPU limit when capped, checkout role, issue and branch, `codeo` version, image freshness, the record's age) are read when the command runs; the host facts are a snapshot from creation. The answer decides the output's shape, every row assertion in `tests/meta.test.sh`, the `Fact | Value | Likely stale` sentence `tests/meta-skill.test.sh` and `docs/skills.md` pin ("a table of thirteen rows"), and whether the `Likely stale` column has to be explained for rows that cannot be stale.
**Options:**
- **(a) Two tables (recommended).** The host snapshot keeps its heading and its `Fact | Value | Likely stale` table, with `Pool role` and `Pool host` added after `Host name` (fifteen rows). Below it, a second heading, `This container, now` (`This sandbox, now` for a sandbox), over a two-column `Fact | Value` table of the live facts. The closing note stays under the snapshot table, so "a snapshot, not a live reading" sits beside the table it describes. A reader can tell at a glance which facts are old.
- **(b) One table.** The live facts are appended as rows with an empty `Likely stale` cell. Shorter output; the closing note then has to say which rows are live, and a row such as `Memory | 31 GiB` (host, at creation) sits a few lines from `Memory limit | 8 GiB` (container, now) with nothing but the wording to tell them apart.

A sketch of (a) inside an issue container on a pool worker:

```
Host that created this container

| Fact | Value | Likely stale |
|---|---|---|
| Captured | 2026-12-12T09:14:03Z (3 days ago) | |
| Created by | the codeo host command | |
| Container | codeo-kbajpai-416 | |
| Image | codeo:e10ce4b | |
| Host name | buildbox | |
| Pool role | worker | |
| Pool host | buildbox-2 | |
| Host user | kbajpai | |
| Host OS | Ubuntu 24.04.1 LTS | ⚠️ |
| … | | |
| Wi-Fi | none | |

This is a snapshot taken when the container was created, not a live reading; ⚠️ marks the facts most likely to have changed since.

This container, now

| Fact | Value |
|---|---|
| Memory limit | 8 GiB |
| Checkout | issue #416 on feat/416-improve-codeo-meta-pool-role |
| codeo | 1.1.1 |
| Image | built from this clone's Dockerfile |
```

**Answer:**
(a) Two tables: the host snapshot (with `Pool role` and `Pool host`) and a live `This container, now` / `This sandbox, now` table. Two additions: write `pool_name=none` whenever `pool_role=none`, so `meta.sh` never shows `unknown: not recorded` for a host with no pool; and for cgroup v1 `memory.limit_in_bytes`, treat the uncapped huge-integer sentinel as no limit, not only the v2 word `max`.

### Q3 — On a host checkout, what does `scripts/meta.sh` print?

**Why it matters:** the criterion asks for "useful local host/checkout info rather than only a dead-end `No host record` message" and does not say which facts. The answer decides whether `meta.sh` gains a live-host path at all, where its facts come from, and one or two tasks with their tests. A container or sandbox missing its record keeps today's recovery hint in every option; that part is fixed by the criterion.
**Options:**
- **(a) The same two tables, read live (recommended).** Heading `This host, now (no container or sandbox)`. The host table is the output of `.devcontainer/codeo-host.sh capture`, which ships beside `scripts/` in the plugin, run by `meta.sh` with a new `--source host` and rendered by the same code that renders a record: name, pool role and host, user, OS, architecture, CPUs, memory, engine, LAN IP, Wi-Fi, with no `Likely stale` marks since nothing is stale. Under it the same live table as Q2 minus the container rows: checkout role, issue and branch, `codeo` version. One line first says there is no host record because this is not a container or sandbox. No fact is probed twice in two scripts. When `codeo-host.sh` is not beside the plugin's scripts, the host table is left out and the checkout table still prints.
- **(b) Checkout facts only.** One line saying this is a host checkout, then the live table (checkout role, issue and branch, `codeo` version). No machine facts: `meta.sh` stays a pure reader and never runs another script for them. Smaller change; "which machine is this" goes unanswered on the host, where the engineer can already see it.
- **(c) (a), but `meta.sh` probes the host facts itself.** No dependency on `codeo-host.sh`; duplicates its OS, memory, LAN and Wi-Fi probes in a second script that has to be kept in step.

In (a) the LAN IP and Wi-Fi name are read by local commands only, as at capture; no network call is made and the public address is never read, so the issue's out-of-scope line holds.

**Answer:**
(a) The live two-table output via `codeo-host.sh capture --source host`: `--name` and `--image` become optional for `--source host`, and the host table omits the container and image rows. When `codeo-host.sh` is absent, the checkout table prints alone.

## Notes`, so they can be corrected in the same round.

## Questions

### Q1 — Does `/codeo:meta` move to `model: haiku`, with the closing block written into the skill?

**Why it matters:** left open at intake. Today the skill runs on `sonnet` and must read `docs/handoff.md` (about 770 lines) to print a closing block whose next goal is "nothing further". #417 settled the same question for `/codeo:doctor` (its Q2, option (a)) and said `/codeo:meta` should be aligned with it. The answer decides the skill's text, the model line `tests/meta-skill.test.sh` pins (`model: sonnet`, and the `Read tool` line), and whether `tests/closing-block.test.sh` gains `meta` beside `doctor` in its "writes the block out itself" checks.
**Options:**
- **(a) `haiku`; the block's three labels written in the skill with meta's fixed next goal; `docs/handoff.md → Closing block` stays as a pointer that is "not to be read" (recommended).** The same form `skills/doctor/SKILL.md` has now. The skill only relays the script's output, so nothing needs the larger model. `tests/meta-skill.test.sh` pins `model: haiku` and the absence of `Read the template`; `tests/closing-block.test.sh` checks meta's labels as it checks doctor's.
- **(b) Stay on `sonnet`, block inlined as in (a).** Removes the large read and keeps the model; costs more per run for a relay job, and the two relay skills then differ for no stated reason.

**Answer:**
(a) `haiku`; the closing block's three labels and meta's fixed next goal written into the skill, with the `docs/handoff.md → Closing block` pointer kept as "not to be read", matching `skills/doctor/SKILL.md`.

### Q2 — Is the live context a second table under the host snapshot, or more rows in the one table?

**Why it matters:** left open at intake. The live facts (cgroup memory and CPU limit when capped, checkout role, issue and branch, `codeo` version, image freshness, the record's age) are read when the command runs; the host facts are a snapshot from creation. The answer decides the output's shape, every row assertion in `tests/meta.test.sh`, the `Fact | Value | Likely stale` sentence `tests/meta-skill.test.sh` and `docs/skills.md` pin ("a table of thirteen rows"), and whether the `Likely stale` column has to be explained for rows that cannot be stale.
**Options:**
- **(a) Two tables (recommended).** The host snapshot keeps its heading and its `Fact | Value | Likely stale` table, with `Pool role` and `Pool host` added after `Host name` (fifteen rows). Below it, a second heading, `This container, now` (`This sandbox, now` for a sandbox), over a two-column `Fact | Value` table of the live facts. The closing note stays under the snapshot table, so "a snapshot, not a live reading" sits beside the table it describes. A reader can tell at a glance which facts are old.
- **(b) One table.** The live facts are appended as rows with an empty `Likely stale` cell. Shorter output; the closing note then has to say which rows are live, and a row such as `Memory | 31 GiB` (host, at creation) sits a few lines from `Memory limit | 8 GiB` (container, now) with nothing but the wording to tell them apart.

A sketch of (a) inside an issue container on a pool worker:

```
Host that created this container

| Fact | Value | Likely stale |
|---|---|---|
| Captured | 2026-12-12T09:14:03Z (3 days ago) | |
| Created by | the codeo host command | |
| Container | codeo-kbajpai-416 | |
| Image | codeo:e10ce4b | |
| Host name | buildbox | |
| Pool role | worker | |
| Pool host | buildbox-2 | |
| Host user | kbajpai | |
| Host OS | Ubuntu 24.04.1 LTS | ⚠️ |
| … | | |
| Wi-Fi | none | |

This is a snapshot taken when the container was created, not a live reading; ⚠️ marks the facts most likely to have changed since.

This container, now

| Fact | Value |
|---|---|
| Memory limit | 8 GiB |
| Checkout | issue #416 on feat/416-improve-codeo-meta-pool-role |
| codeo | 1.1.1 |
| Image | built from this clone's Dockerfile |
```

**Answer:**
(a) Two tables: the host snapshot (with `Pool role` and `Pool host`) and a live `This container, now` / `This sandbox, now` table. Two additions: write `pool_name=none` whenever `pool_role=none`, so `meta.sh` never shows `unknown: not recorded` for a host with no pool; and for cgroup v1 `memory.limit_in_bytes`, treat the uncapped huge-integer sentinel as no limit, not only the v2 word `max`.

### Q3 — On a host checkout, what does `scripts/meta.sh` print?

**Why it matters:** the criterion asks for "useful local host/checkout info rather than only a dead-end `No host record` message" and does not say which facts. The answer decides whether `meta.sh` gains a live-host path at all, where its facts come from, and one or two tasks with their tests. A container or sandbox missing its record keeps today's recovery hint in every option; that part is fixed by the criterion.
**Options:**
- **(a) The same two tables, read live (recommended).** Heading `This host, now (no container or sandbox)`. The host table is the output of `.devcontainer/codeo-host.sh capture`, which ships beside `scripts/` in the plugin, run by `meta.sh` with a new `--source host` and rendered by the same code that renders a record: name, pool role and host, user, OS, architecture, CPUs, memory, engine, LAN IP, Wi-Fi, with no `Likely stale` marks since nothing is stale. Under it the same live table as Q2 minus the container rows: checkout role, issue and branch, `codeo` version. One line first says there is no host record because this is not a container or sandbox. No fact is probed twice in two scripts. When `codeo-host.sh` is not beside the plugin's scripts, the host table is left out and the checkout table still prints.
- **(b) Checkout facts only.** One line saying this is a host checkout, then the live table (checkout role, issue and branch, `codeo` version). No machine facts: `meta.sh` stays a pure reader and never runs another script for them. Smaller change; "which machine is this" goes unanswered on the host, where the engineer can already see it.
- **(c) (a), but `meta.sh` probes the host facts itself.** No dependency on `codeo-host.sh`; duplicates its OS, memory, LAN and Wi-Fi probes in a second script that has to be kept in step.

In (a) the LAN IP and Wi-Fi name are read by local commands only, as at capture; no network call is made and the public address is never read, so the issue's out-of-scope line holds.

**Answer:**
(a) The live two-table output via `codeo-host.sh capture --source host`: `--name` and `--image` become optional for `--source host`, and the host table omits the container and image rows. When `codeo-host.sh` is absent, the checkout table prints alone.

### Q4 — #402 (`feat/402-install-codeo-host-command-man`, kbajpai, at `plan`) also changes `.devcontainer/README.md`: proceed, sequence or re-scope?

**Why it matters:** `overlap.sh` reports `402	glob:.devcontainer/README.md`. #402's footprint lists this path (the install and host-command text). Two branches editing one file merge cleanly only when they touch different parts; deciding now sets whether this plan's Task 10 or Task 2/3 waits for #402, edits a different section, or drops the edit.
**Options:** proceed and coordinate · sequence after #402 · re-scope. I recommend proceed and coordinate: #402 documents installing the host command (an install section), this plan adds the pool keys to the record paragraph and a `CODEO_*` list line, and the two are different regions; whichever merges second rebases.

**Answer:**

### Q5 — #402 (`feat/402-install-codeo-host-command-man`, kbajpai, at `plan`) also changes `tests/script-help.test.sh`: proceed, sequence or re-scope?

**Why it matters:** `overlap.sh` reports `402	glob:tests/script-help.test.sh`. #402's footprint lists this path (its tool lists and per-tool data, where this plan adds `scripts/meta.sh` and new `tool_env` names). Two branches editing one file merge cleanly only when they touch different parts; deciding now sets whether this plan's Task 10 or Task 2/3 waits for #402, edits a different section, or drops the edit.
**Options:** proceed and coordinate · sequence after #402 · re-scope. I recommend proceed and coordinate: #402 documents installing the host command (an install section), this plan adds the pool keys to the record paragraph and a `CODEO_*` list line, and the two are different regions; whichever merges second rebases.

**Answer:**

### Q6 — #402 (`feat/402-install-codeo-host-command-man`, kbajpai, at `qc`, sent back to `/codeo:implement`) also changes `README.md`: proceed, sequence or re-scope?

**Why it matters:** `overlap.sh` reports `402	README.md` and `402	glob:README.md`. QC round 2 sent this plan back, and round 2 of the plan adds `README.md` to the footprint to correct one table row, the `/codeo:meta` row at line 72 (it says the skill "reads one file and writes nothing"). #402's branch adds one paragraph near the top of `README.md` about `install.sh` and touches no table row. Two branches editing one file merge cleanly only when they touch different parts.
**Options:** proceed and coordinate · sequence after #402 · re-scope. I recommend proceed and coordinate: the two edits are a paragraph in the install text and one row of the skills table, far apart, and whichever merges second takes the other's change in a clean merge. Re-scope would leave the README row untrue (QC finding F3).

**Answer:**

## Notes

Calls the plan makes unless an answer above or a note here says otherwise:

- **Pool facts in the record.** `codeo-host.sh capture` writes two new keys, `pool_role` and `pool_name`, read from `serve.conf` under `${CODEO_SERVE_HOME:-${CODEO_HOME:-$HOME/codeo}}` with a line loop (never sourced), by the same first-match rule as `machine_role` in `codeo-pool.sh` and `codeo-serve.sh` (a third copy, marked "keep in step", because `codeo-host.sh` must stand alone on a bare host). A host with no `serve.conf` writes `pool_role=none`; `meta.sh` shows `none` for it and `unknown: not recorded` for a record written before the keys existed. Both rows are unmarked.
- **`none` as a clean value.** A wired Linux host with no wireless interface (no `/sys/class/net/*/wireless`, seam `CODEO_SYS_NET`) records `wifi=none`, without running `iwgetid` or `nmcli`. `meta.sh` prints ⚠️ only on a stale-prone row whose value is neither `none` nor `unknown: …`.
- **Sandbox wording.** `source=sandbox` says "this sandbox" in the heading, the late-record note and the footer; every other source keeps "this container".
- **Live facts and their sources.** Memory limit from cgroup v2 `memory.max` (v1 `memory.limit_in_bytes`), shown only when capped; CPU limit from `cpu.max` likewise. Checkout role from the clone's own `.devcontainer/scripts/role.sh` when the working directory is in a repository that has it, else branch alone from `git`. `codeo` version from `.claude-plugin/plugin.json` beside the script. Image freshness from the clone's `image-check.sh` when present. A fact with no source here is left out, not printed as unknown. The record's age is appended to `Captured`.
- **`--help`.** `meta.sh -h` and `--help` print a help text in the NAME / SYNOPSIS form the host scripts use and exit 0; `scripts/meta.sh` joins `tests/script-help.test.sh`. Any other argument beginning with `-` is a usage error, exit 2; the record path stays the one positional argument.
- **ShellCheck.** `scripts/meta.sh:41` (SC1007) becomes one assignment per variable.
- **One pull request**, no split: the record's new keys and their display are not useful apart.
- **Other workflows in flight** (`inflight.sh --except 416`, 2026-12-15): #359, #402 and #420 are all at `init` with no footprint and no changed paths yet, so there is nothing to compare; the check runs again on the written footprint at the hand-off. #402 (install the `codeo` host command and its man page) is the one most likely to touch `.devcontainer/` beside this change.

## Outcome

| | |
|---|---|
| Plan | `docs/plans/2026-12-15-improve-codeo-meta-416.md` (approved by the engineer; unstaged until the engineer commits it) |
| Shape | A plan under `docs/plans/` (11 test-first tasks); the standing reference is `docs/skills.md`'s `meta` section, so no separate `docs/<slug>.md` |

**Decisions** (Q1-Q3 answered option (a); Q4-Q5 *proceed and coordinate*):
- `/codeo:meta` moves to `model: haiku` with the closing block inlined, as `/codeo:doctor` did in #417. Rejected: staying on `sonnet`.
- Two tables: the host snapshot (15 rows, adding `Pool role` and `Pool host`) and a live `This container, now` / `This sandbox, now` table. Rejected: live rows appended to one table.
- A host checkout prints `codeo-host.sh capture --source host` (name and image optional for that source) plus a checkout table, and the checkout table alone when the script is absent. Rejected: checkout facts only; a second set of probes inside `meta.sh`.
- `pool_name=none` whenever `pool_role=none`; the cgroup v1 uncapped sentinel counts as no limit, not only v2 `max`.
- The plan's own calls: `wifi=none` on a wired Linux host (needs a non-`lo` interface in `/sys/class/net` as evidence); no ⚠️ on `none` or `unknown:` values; the live table also follows the missing-record hint; `meta.sh --bogus` is the one non-zero exit (2); one pull request.

**Intake questions resolved here:** `model: haiku` (Q1) and a second table below the snapshot (Q2) — `init.md` still records both as open at intake, because they were.

**Documentation the plan changes (Task 10):** `docs/skills.md` (`meta` section, with a Mermaid flowchart of the three modes), `docs/setting-up.md` (host record paragraph), `.devcontainer/README.md` (record keys, and the capture diagram if it lists them), `.sbx/README.md`. No wiki module; `docs/handoff.md` unchanged.

**Overlap:** #402 (`feat/402-install-codeo-host-command-man`, kbajpai) also edits `.devcontainer/README.md` and `tests/script-help.test.sh`, in other regions: proceed and coordinate (Q4, Q5). The `skill:meta` lease is held.

### Round 2

2026-12-15

(send-back from qc.md round 2)

| | |
|---|---|
| Plan | `docs/plans/2026-12-15-improve-codeo-meta-416-round-2.md` (unstaged until the engineer commits it) |
| Shape | A plan under `docs/plans/`, 4 test-first tasks; the standing reference stays `docs/skills.md`'s `meta` section |

**Why.** QC round 2 found that round 1's plan told `fact_pool` to read `serve.conf` under a hardcoded `$HOME/codeo`, where every other managed script uses `@CODENAME@`. In a project whose codename is not `codeo`, a pool controller records `pool_role=none` (acceptance criterion 1), and `meta.sh` on a host checkout, which runs the plugin's own copy, has the same blind spot. The code did what the plan said; the plan was wrong.

**Decisions** (settled with the engineer):
- The managed template says `@CODENAME@`; this repository's rendered copy keeps `codeo`, and `tests/host.test.sh` compares the script with the template rendered for `codeo`.
- `meta.sh` on a host checkout reads `.codename` through `config.sh` and passes `CODEO_SERVE_HOME=$HOME/<codename>` to the plugin's own `codeo-host.sh`, unless `CODEO_SERVE_HOME` or `CODEO_HOME` is set. Rejected: running the checkout's own copy; fixing the template only.
- Polish folded in: the `mktemp` failure message (F6), the sandbox pointer on the host-checkout line (F5), the `--help` corrections (F12), the `docs/skills.md` bullet (F13), the WSL exception for `wifi=none` in two pages (F18), and the `README.md` row (F3). Left for `/codeo:triage`: F7 (cgroup v1 CPU limit), F8, F9, F10, F14 and the two load-dependent test failures.
- Q6 (overlap with #402 on `README.md`): proceed and coordinate; the engineer's answer was given in the conversation.

**Documentation the plan changes (Task 3):** `README.md` (the `/codeo:meta` row), `docs/skills.md` (`meta`), `docs/setting-up.md`, `.devcontainer/README.md`. No wiki module.

**Overlap:** #402 (`feat/402-install-codeo-host-command-man`) also edits `.devcontainer/README.md`, `tests/script-help.test.sh` (round 1, Q4 and Q5) and `README.md` (Q6), in other regions. The `skill:meta` lease is held.

### Footprint

```
files:      scripts/meta.sh, .devcontainer/codeo-host.sh, templates/containers/.devcontainer/codeo-host.sh, templates/containers.manifest, .devcontainer/scripts/devcontainer-start.sh, skills/meta/SKILL.md, tests/host.test.sh, tests/devcontainer.test.sh, tests/meta.test.sh, tests/meta-skill.test.sh, tests/script-help.test.sh, tests/closing-block.test.sh, docs/skills.md, docs/setting-up.md, .devcontainer/README.md, .sbx/README.md, changelog.d/416.md, docs/plans/2026-12-15-improve-codeo-meta-416.md, README.md, tests/containers.test.sh, docs/plans/2026-12-15-improve-codeo-meta-416-round-2.md
wiki:       none
exclusive:  skill:meta
sequenced:  beside #402 — .devcontainer/README.md, different regions (Q4); beside #402 — tests/script-help.test.sh, different regions (Q5); beside #402 — README.md, a skills-table row against an install paragraph (Q6)
```

## Log

- 2026-12-15 — Q1-Q3 raised · cost: codeo 1.1.1 · 1m · fable-5-2 94k in + 842k cached / 5k out · time: model 0m56s · tools 0m12s · network 0m00s · engineer 0m00s · idle 0m00s · wall 1m08s · on linux-x86_64
- 2026-12-15 — Q4-Q5 raised (overlap with #402); plan approved and written · cost: codeo 1.1.1 · 40m · fable-5-2 112k in + 1.2M cached / 11k out · sonnet-5-5 172k in + 2.2M cached / 37k out · time: model 5m57s · tools 0m41s · network 0m00s · engineer 33m17s · idle 0m00s · wall 39m55s · on linux-x86_64
- 2026-12-15 — planned: docs/plans/2026-12-15-improve-codeo-meta-416.md · cost: codeo 1.1.1 · 114m · fable-5-2 112k in + 1.2M cached / 11k out · sonnet-5-5 351k in + 2.8M cached / 41k out · time: model 6m39s · tools 0m43s · network 0m00s · engineer 106m33s · idle 0m00s · wall 113m55s · on linux-x86_64
- 2026-12-15 — round 2: Q6 raised (overlap with #402 on README.md) · cost: codeo 1.1.1 · 3m · fable-5-2 315k in + 2.6M cached / 10k out · time: model 1m38s · tools 0m38s · network 0m00s · engineer 0m28s · idle 0m00s · wall 2m44s · on linux-x86_64
- 2026-12-15 — round 2 planned: docs/plans/2026-12-15-improve-codeo-meta-416-round-2.md · cost: codeo 1.1.1 · 9m · fable-5-2 317k in + 2.9M cached / 11k out · sonnet-5-5 325k in + 1.7M cached / 9k out · time: model 2m52s · tools 1m01s · network 0m00s · engineer 4m49s · idle 0m00s · wall 8m42s · on linux-x86_64
