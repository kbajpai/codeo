# Issue #244 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/244 |
| Branch | `feat/244-clock-codeo-runs-time-buckets` |
| Owner | kbajpai |
| Updated | 2026-12-11 |

## Where this stands

Round 1. Exploration is done and brainstorming has run. Five questions are open; the plan is not drafted until they are answered.

What exploration established, so the questions below are grounded:

- **The session transcript has what the clock needs.** Each line carries a timestamp; `tool_use` and its `tool_result` bracket a tool call; an `api-request` entry marks when a model call started and the `assistant` entry when it ended; a permission prompt shows as a `permissionDecision` on the result. Subagent transcripts sit beside it under `<session>/subagents/`. `scripts/usage.sh` already reads the same files for tokens, so the clock is a second reader of them, not a new data source.
- **The `## Log` line is parsed.** `lib/version.sh` reads `cost: codeo <version>` and requires it first after `cost: `. `scripts/dossier-check.sh` requires ` · cost: ` in every Log line. So the breakdown has to come after the version stamp, separated by ` · `.
- **Tables above the closing block are already allowed** by `docs/handoff.md → Closing block` ("tables go above the rule"). No existing test forbids it.
- **`archive.sh` never reads the Log**, and nothing is committed after a merge (close rule), so the workflow total comment on the issue is a GitHub comment, not a dossier edit. `scripts/github.sh` has `pr comment`, which posts to the issues API and so works for an issue number; a named `issue comment` verb is a small addition.
- **The `codeo` CLI runs on the host** and cannot see the plugin's `scripts/` or the session transcript. A new subcommand there touches the man page, completions, help, the template manifest and about six tests.

## Questions

### Q1 — How do you tell "network / GitHub" time from "tool execution" time?

**Why it matters:** the transcript only says a Bash call ran for N seconds. Which bucket it lands in decides whether a slow `git push` counts against the machine or against the network, and the comparison table is only meaningful if network time is kept out of the machine's number.
**Options:**
- **A.** By the command text: a Bash call whose command runs `gh`, `scripts/github.sh`, or `git` with `push`, `fetch`, `pull`, `clone`, `ls-remote`, or `curl`/`wget`, is network; every other tool call is tool execution. A call mixing both (a script that builds and then pushes) counts as network only when the whole call is a network command, otherwise as tool execution. (My pick: cheap, no instrumentation, and the rule is one list that the docs state.)
- **B.** Only calls to `scripts/github.sh` and `gh` are network; `git push` and `fetch` stay in tool execution.
- **C.** Instrument the scripts to emit their own network timings. More exact, but every script that calls out would need to change.

**Answer:**
Go with the recommended pick (option A). — engineer, in the session, 2026-12-11: "Go with your picks" (recorded here by the plan step on their word, so the answer survives the conversation).

### Q2 — What separates "engineer wait" from "idle"?

**Why it matters:** from the transcript alone, a gap with no entries looks the same whether you were reading, away, or the session was just open. The rule chosen here decides what `idle` can ever hold, and the issue wants both kept out of the machine comparison either way.
**Options:**
- **A.** Engineer wait is a gap that ends at a message you typed, or at a permission prompt or question you answered, after the assistant stopped on a question, a gate or a dossier stop. Idle is any other gap longer than 60 seconds with nothing pending (for example, time between a background task finishing and the next turn). Time spent waiting on a background subagent counts as model time. (My pick.)
- **B.** Everything between the assistant's last message and your next message is engineer wait; idle only ever holds gaps inside a turn (a hung tool call past its timeout).
- **C.** Merge them in the table and show one "waiting on a person" row. This drops a bucket the issue lists, so it needs your say.

**Answer:**
Go with the recommended pick (option A). — engineer, in the session, 2026-12-11: "Go with your picks" (recorded here by the plan step on their word, so the answer survives the conversation).

### Q3 — Where does the clock live, and how do you run "one run's totals"?

**Why it matters:** decides whether this is a new script plus a skill call or a `codeo` host subcommand, and so how many files and tests change.
**Options:**
- **A.** A new `scripts/clock.sh` with subcommands: one for a step's tables and Log part, one for a run's per-step and overall totals (read from the `## Log` lines in the issue's dossier, live or under `.codeo/done/`), one for the machine comparison. `usage.sh` stays as it is, so the existing `cost:` parsers keep working. You run it with `bash`, and each skill calls it. (My pick: the totals must read Log lines, which are in the repo, so no transcript is needed at run time.)
- **B.** Same, plus a `codeo clock <N>` host subcommand that wraps it. Convenient from outside the container, but it adds the man page, completion, help, manifest and about six tests, and the host side cannot read a container's repository without more plumbing.
- **C.** Fold the buckets into `usage.sh`. One fewer file, but it changes a script four skills and three tests depend on.

**Answer:**
Go with the recommended pick (option A). — engineer, in the session, 2026-12-11: "Go with your picks" (recorded here by the plan step on their word, so the answer survives the conversation).

### Q4 — What does the machine comparison read, and how is a machine named?

**Why it matters:** the Log lines say how long each step took but not on which machine, and a run can be started in one container and finished in another. Without a recorded label the comparison has nothing to put a column on. This decides what is written into the Log line and the posted comment.
**Options:**
- **A.** The Log time part carries a short machine tag, and the posted workflow total comment carries the full label. The tag and label come from `~/.codeo-host` (`host_name`, `host_os`, `host_arch`, `host_cpus`, `host_memory`, `engine`), never from `lib/machine.sh`, which names a checkout, not hardware. The comparison command reads the total comments of the benchmark issues (via `github.sh`) and puts one column per distinct label. Where there is no host record, the column is labelled `unrecorded` and says so. (My pick.)
- **B.** Machine label only in the posted comment, not in Log lines. A smaller Log line, but a run that was moved between machines cannot be told apart from the dossier alone.
- **C.** The comparison reads local dossiers only, so you copy the results from each machine yourself. No GitHub reads, but the comparison is manual.

**Answer:**
Go with the recommended pick (option A). — engineer, in the session, 2026-12-11: "Go with your picks" (recorded here by the plan step on their word, so the answer survives the conversation).

### Q5 — What is the fixed benchmark issue, and how is it started?

**Why it matters:** the runs are only comparable if the work is identical, and it must not depend on the state of `main` at run time. This decides whether there is a committed issue text, a script that files it, and what the task itself is.
**Options:**
- **A.** A committed issue text (`docs/benchmark-issue.md`, with the title, body, acceptance criteria and the exact steps), and `scripts/clock.sh bench` files a fresh copy for each run through `github.sh`, labelled `benchmark`. The task is self-contained: add one small shell script with a test under a directory it creates, so it needs no other repository state. Each run goes init → plan → implement → qc, then `/codeo:close` abandons it; nothing merges. (My pick: a fresh issue per run means no reset step, and a label lets the comparison find them.)
- **B.** One permanent benchmark issue, reopened for every run. No new issues, but its history grows and its comments mix machines.
- **C.** Only the committed text; you file each copy by hand with `/codeo:issue`. Least code, but each filing can drift in wording.

**Answer:**
Go with the recommended pick (option A). — engineer, in the session, 2026-12-11: "Go with your picks" (recorded here by the plan step on their word, so the answer survives the conversation).

## Notes

Decided without asking, as defaults you can overrule at the draft review:

- **Wall time** runs from the skill's invocation to the moment the table is computed. A step's tables and its `## Log` part come from one snapshot, so the five buckets sum to the wall time, and the final message prints the same figures the Log line records.
- **Unmeasured** is printed as `unmeasured` (never `0`) when the transcript lacks the entries a bucket needs, such as an older Claude Code, or a session resumed with `--since` that has no invocation marker.
- **Table layout** follows the issue's illustrative example (icons, bold totals, block-character bars). Tokens show input, cached, output and total with no money, subagents on their own rows and in the all-models row.
- **The closing-block rule** gets one added sentence in `docs/handoff.md` that the clock tables sit above the rule, and each of the five skills calls the clock before its closing block. Standalone skills are untouched.
- **The workflow total** is posted by close on a merged close, an abandon and a stash, through a new `github.sh issue comment` verb. A failed post is reported with the body, as close already does for its PR comment.
- **Pace of the clock:** one pass over the transcript with `jq`, the way `usage.sh` does, so it adds no meaningful time to a step.
- **Linux, macOS and WSL** use the same `jq`-based reader and the same output format; `date` is only used through `jq`, so nothing differs between GNU and BSD tools. The DGX Spark is treated as Linux, and the docs list what it cannot do.

## Outcome

| | |
|---|---|
| Plan | `docs/plans/2026-12-11-clock-time-buckets-244.md` (unstaged, awaiting commit) |
| Shape | `$PLANS` implementation plan, 11 tasks, tests first; no reference doc (the design is small, and `docs/clock.md` is written by Task 10) |
| Documentation moved | `docs/clock.md` (new), `docs/benchmark-issue.md` (new), `docs/handoff.md`, `docs/dossier.md`, `docs/skills.md`, `README.md`, `changelog.d/244.md`; no wiki module |

**Decisions (Q1-Q5, all the recommended option, on the engineer's "Go with your picks").** Network vs tools by command text; engineer wait = a gap ending at a typed message after an assistant stop or a permission prompt, idle = other gaps over 60 s, subagent waits count as model; a new `scripts/clock.sh` (`snap`, `log`, `table`, `run`, `compare`, `bench`), `usage.sh` untouched; a short machine tag in each Log line and the full label plus a hidden record in the posted comment, from `~/.codeo-host`; a committed benchmark issue text filed fresh per run with a `benchmark` label.

**Rejected.** Only `gh`/`github.sh` as network; instrumenting scripts; merging engineer wait and idle; a `codeo` host subcommand; folding into `usage.sh`; label only in the comment; local-dossiers-only comparison; one reused benchmark issue; filing it by hand.

**Settled by the plan, not asked.** Wall time runs from invocation to the snapshot, one snapshot feeds both the table and the Log part; unmeasured buckets print `unmeasured` with a remainder row; `jq`-only time arithmetic for identical output on Linux, macOS and WSL; closing-block rule gets one sentence; the total is posted by `close` through a new `github.sh issue comment` verb.

**Intake questions resolved.** None; `init.md` recorded none open.

**Leases.** `skill:init`, `skill:plan`, `skill:implement`, `skill:qc`, `skill:close`, taken for #244. No other workflow in flight, no overlap.

### Footprint

```
files:      scripts/clock.sh, lib/clock.jq, lib/host.sh, scripts/github.sh, skills/init/SKILL.md, skills/plan/SKILL.md, skills/implement/SKILL.md, skills/qc/SKILL.md, skills/close/SKILL.md, tests/clock.test.sh, tests/fixtures/clock/**, tests/github.test.sh, tests/init-skill.test.sh, tests/plan-skill.test.sh, tests/implement-skill.test.sh, tests/qc-skill.test.sh, tests/close-skill.test.sh, tests/fixtures/skills-inventory.rules.sha256, docs/clock.md, docs/benchmark-issue.md, docs/handoff.md, docs/dossier.md, docs/skills.md, docs/skills-inventory.md, docs/plans/2026-12-11-clock-time-buckets-244.md, README.md, changelog.d/244.md
wiki:       none
exclusive:  skill:init, skill:plan, skill:implement, skill:qc, skill:close
sequenced:  none
```

## Log

- 2026-12-11 — Q1-Q5 raised · cost: codeo 1.1.0 · 3m · fable-5-2 7k in + 253k cached / 2k out · sonnet-5-5 132k in + 901k cached / 17k out
- 2026-12-11 — planned: docs/plans/2026-12-11-clock-time-buckets-244.md · cost: codeo 1.1.0 · 3m · sonnet-5-5 28k in + 1.3M cached / 17k out
