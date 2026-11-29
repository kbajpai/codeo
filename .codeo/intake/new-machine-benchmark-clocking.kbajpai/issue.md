# Issue (draft) — issue

## Problem statement

The engineer wants to know which machine runs the codeo pipeline fastest: Linux, macOS, WSL or a DGX Spark. The plan is to put one throwaway issue through the workflow on each machine and clock it. Wall time on its own isn't enough. The clock should split each run into execution time, waiting time, idle time and similar buckets, so the machines can be compared like for like.

Today the only timing is the `cost:` part of each step's `## Log` line (`scripts/usage.sh`): wall time since the skill was invoked, plus tokens per model. It doesn't break the time down, and nothing collects it across steps or across machines. `/codeo:meta` records which host created the container, so a run could be tied to its machine. I found no existing issue covering this (searched for benchmark, timing, wall time, clock and performance).

## Questions

### Q1 — What this issue delivers
- **A.** Only the clock: a per-step and per-run time breakdown that any workflow records. The throwaway runs on the four machines happen afterwards, outside this issue.
- **B.** The clock, plus a fixed throwaway benchmark issue (a small task that is the same every time) so that every machine runs identical work.
- **C.** B, plus the four runs done and their results compared, as part of this issue's acceptance criteria.
**Answer:**

### Q2 — The time buckets
My proposed split of a step's wall time is:
- **model:** waiting on Claude's responses;
- **tool execution:** scripts, builds and tests running on the machine;
- **network/GitHub:** `gh`, `git push` and fetch, and CI;
- **engineer wait:** time at a question or gate until you answer;
- **idle:** the session open with nothing happening.

Is that the set you want? Add, merge or drop buckets. Machine performance shows up mostly in tool execution, so engineer wait and idle would be kept out of the comparison.
**Answer:**

### Q3 — Where results show up
- **A.** Each step's `## Log` line gains the breakdown, and a command prints one run's totals.
- **B.** A, plus a comparison table across runs, one column per machine, labelled from the `/codeo:meta` host record.
- **C.** Something else?
**Answer:**

### Q4 — What happens to the throwaway runs
Each run would claim the issue, cut a branch and open a PR. Should each run:
- **A.** stop at QC and then be abandoned, so nothing merges;
- **B.** go up to opening the PR, which is then closed unmerged;
- **C.** something else, for example a fresh copy of the throwaway issue for each machine?
**Answer:**
