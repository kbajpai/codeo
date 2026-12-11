### Description

The clock from #244 reports a network bucket that is always zero, and several statements in its docs and skills say more than the code does.

- **Network bucket reads zero.** A call counts as network only when the whole command is a network command, so chained commands (`git fetch && …`, `gh … | jq`) land in tools. On #244 all 8 Log lines read `0m00s` network, while 34 of 165 Bash calls ran `git push`, `git fetch` or `gh`. MCP and WebFetch calls also land in tools.
- **`docs/clock.md:180`** says "Only the stops that do no work are in that case", but init's gate and question stops before its first Log line do work and their time is lost.
- **Each `SKILL.md` table step** says an exit that wrote no Log line takes a snapshot, then says the role-guard and lock stops (which write none) take none.
- **`docs/clock.md:176` and `docs/benchmark-issue.md:29`** say `compare` works "from anywhere" or "on any machine". Without `--file` it reads GitHub through `github.sh` and needs `.codeo/config.json`; run from `/tmp` it fails, and `clock.sh` hides the cause by sending stderr to `/dev/null`.
- **The moved-machines check** compares only `<os>-<arch>`, so a move between two hosts with the same tag is not caught; runs with no host record all fall into one `unrecorded` column.

### Motivation / Context

The benchmark compares a task across machines by bucket. With network always zero, the comparison folds network time into tools, and the table misreports where a run spent its time.

### Key Requirements

- The network bucket counts the network segments of a chained or piped command, not only a command that is wholly network.
- The docs and skill text state which exits take a snapshot, and what `compare` needs to run.
- A `compare` that cannot read the project's config says so instead of failing silently.
- A move between two hosts of the same `<os>-<arch>` is caught, or the docs name it as a limit.

### Acceptance Criteria

- [ ] A chained command with a `git`, `gh` or `curl` segment adds that segment's time to the network bucket; a test covers it.
- [ ] `docs/clock.md` and the five `SKILL.md` table steps agree on which exits take a snapshot, with no sentence contradicting another.
- [ ] `compare` run without `--file` outside a configured project prints why it cannot read the issue.
- [ ] `docs/clock.md` and `docs/benchmark-issue.md` no longer say `compare` works from anywhere.
- [ ] The moved-machines behaviour for same-tag hosts is either fixed with a test or written down as a limit.
- [ ] `bash tests/run.sh` passes.

### Out of Scope

- Pricing, money cost or any new bucket.
- Changing how the Log line is written.

### Reference

- `.codeo/done/244/qc.md`, round 5, findings K1-K4 and K6 (non-blocking).
- Pull request for #244; `docs/clock.md` (Limits).
