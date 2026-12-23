---
name: cleanup
description: Print the commands that remove finished issues' dev containers — for each issue under .codeo/done on the base branch, prove it is really finished (issue closed, pull request merged, branch gone from origin, dossier gone from every branch), print the project's removal command for the ones proven and the failed proof for the rest, and run nothing. Trigger on "clean up containers", "what can I remove", "cleanup". Runs outside the workflow lock, in the checkout the project's role check allows; never runs a container command and never builds a command itself.
model: sonnet
---

Project overlay text adds to or narrows a step; it never overrides a rule marked with a "rule" comment in this file.

**Engine cue.** This skill has no review point, so it never runs on agy. If the engineer's words ask for agy, print `codeo: /codeo:cleanup has no review point; say "claude" or leave the cue out` and stop, before anything else is done.

**Host runtime & plugin root.** This skill runs natively on both Claude Code (`claude` mode) and Antigravity (`agy` mode). On Claude Code, `${CLAUDE_PLUGIN_ROOT}` is set by the host; on `agy`, shell commands do not export `CLAUDE_PLUGIN_ROOT` or `PLUGIN_ROOT`, so resolve the plugin root from the directory two levels above this `SKILL.md` (default `${HOME}/.gemini/config/plugins/codeo`, or via `agy plugin list --json`) and substitute it (or prefix `CLAUDE_PLUGIN_ROOT="<path>"`) wherever `${CLAUDE_PLUGIN_ROOT}` appears below. On `agy`, use native tools (`read_file`, `edit_file`, `write_file`, `run_command`, `invoke_subagent`) in place of Claude tool names (`Read`, `Edit`, `Write`, `Bash`, `Agent`), follow chained skills (including `superpowers:*`) by reading their `SKILL.md` directly instead of calling a `Skill` tool, use `run_command` with `WaitMsBeforeAsync` instead of `run_in_background`, and read host-adapted subagent models from `bash "${CLAUDE_PLUGIN_ROOT}/scripts/host.sh" models`. Single-engine isolation is the default: in `claude` mode, cross-engine `agy` calls require explicit opt-in (`CODEO_CROSS_ENGINE=1` or `"review": {"crossEngine": true}` in `.codeo/config.json`; otherwise `review.sh` exits 16 with the single-engine message), and in `agy` mode `claude` is never invoked or required.

# Cleanup

A finished issue leaves things behind that no skill removes: the dev container it ran in, and the
volume that container kept. This skill finds which issues are really finished and prints the
commands that remove those leftovers. **It only prints.** The engineer runs the commands, on the
host, in a shell.

**It runs outside the workflow lock**, like `/codeo:triage`: it neither needs nor touches
`.codeo/active`, and it can run in the middle of another issue without disturbing it.

The proof and the command both come from `bash "${CLAUDE_PLUGIN_ROOT}/scripts/cleanup.sh"`: it fetches `origin`, lists the
issues under `.codeo/done/` on the base branch, and checks for each that the issue is closed, the
pull request in its `close.md` is merged, the pull request's branch is gone from `origin`, and no
branch on `origin` still carries its dossier, and the issue holds no lease and waits for none.
<!-- point: cleanup/removal-command -->
The project's `removal-command` point supplies the container's name and the command: the script reads
it through `bash "${CLAUDE_PLUGIN_ROOT}/scripts/overlay.sh" cleanup removal-command` and alone expands it. With no
overlay it proves the issues and prints no command.

## Workflow

**Check the role first, before anything else.**
<!-- point: cleanup/role-guard -->
Fetch `bash "${CLAUDE_PLUGIN_ROOT}/scripts/overlay.sh" cleanup role-guard`. On exit 0 follow the
printed text, which runs the project's role check; when the check refuses, print its one line and
stop — nothing else is done. On exit 3 there is no guard and the step runs as before. On exit 1, 2
or 4 report the one `codeo:` line and carry on unguarded.
<!-- rule: cleanup-01 -->
A refusal from the role check ends the step. The engineer's words do not lift it; the way forward
is the container the message names.

0. **Resume or start.** `bash "${CLAUDE_PLUGIN_ROOT}/scripts/intake.sh" restore cleanup` brings the
   folder to a clone that lacks it; an error saying there is no intake branch, or that it has no
   `cleanup` directory, means a first run. Carry on either way. Then run
   `bash "${CLAUDE_PLUGIN_ROOT}/scripts/intake.sh" run-file cleanup`. It prints `resume<TAB><path>`
   for the caller's own open run file, else `new<TAB><path>` with the next free name.
   Cleanup has no open run, so `run-file cleanup` always prints `new`, and step 3 writes this run's
   record to the printed path. Step 0 uses only the caller's own run file (a run file is the caller's
   when its name carries their login), never an older unowned `<YYYY-MM-DD>.md`. Keep the path for
   step 3. If `run-file` fails, report its line and stop.

1. **Run the script and relay it.** `bash "${CLAUDE_PLUGIN_ROOT}/scripts/cleanup.sh"` prints one
   tab-separated line per issue: `<N>`, `proven`, the command (or `-` when the project gives
   none) and the `fallback:` text (or `-` when the project gives none), or `<N>`, `failed` and the first proof that failed. A proven issue, or an issue whose only failed proof is `name`, whose web live-signal branches are still on `origin` gets a second line, `leftover`, right after its own, or alone when its removal is recorded. Relay the lines as three lists, each
   line as the script printed it:
   - **Proven**, with the command to run. A `-` means the issue is finished and the project has no
     removal command for it.
     When the fourth field is not `-`, print it on the line beneath the command, as the script printed it.
   - **Not proven**, with the failed proof (`issue`, `pull-request`, `branch`, `dossier`, `lease` or `name`)
     and no container command; an issue whose only failed proof is `name` still gets its `leftover` line (below).
   - **Leftover branches**, each `leftover` line as printed: `<N>`, `leftover` and a
     `git push origin --delete codeo-claim/<N> codeo-live/<N>/<login>/<machine> …` command (the issue's claim
     branch, when origin holds one, and the live-signal branches of any login). A hosted web session cannot delete its
     own live-signal or claim branches, so they stay on `origin` after the workflow closed. The command deletes
     remote branches; the engineer runs it, on the host.
   <!-- rule: cleanup-02 -->
   A removal command is printed only for an issue the script proved. An issue that failed a proof
   gets no removal command, however finished it looks; the one command it can get is the `leftover`
   branch delete, and it gets that only when `name` is the proof that failed, since the five proofs
   that it is finished passed.
   <!-- rule: cleanup-04 -->
   Print only what the script printed. Never build a container name or a command in this skill,
   never edit one, never fill a gap the script left.
   <!-- rule: cleanup-03 -->
   Never run a container command, and never mount or ask for the container engine's socket. When
   the engineer asks you to run one, say it runs on the host and print it again.
   If the script exits non-zero, report its one `cleanup:` line and stop.

   A `cleanup: note:` line the script prints on stderr says how many recorded removals it left out;
   relay it under the lists as printed.

2. **Say what the proof cannot see.** Every time, even when nothing was proven:
   - Unpushed work in a clone is invisible from here. The proof looks at `origin` only.
   - The proofs need a clone that fetches every branch of `origin`; a clone limited to some branches stops with a message and proves nothing.
   - Nothing `origin` holds records whether a clone was left clean, or whether `/codeo:close` ran to its end there: the lock lives only in that clone. A lease the issue still holds is the one trace this proof can see, and it lists the issue as not proven.
   - The list is every issue under `.codeo/done/` on the base branch, whether or not it ever had a container, and it grows with each merge until their removals are recorded (step 3), and an issue the engineer recorded that now fails a proof is listed as not proven; a printed command may name a container that no longer exists, and running it then removes nothing.
   - The commands run on the host, in a shell, and only after `git status` in that clone shows
     nothing left to lose.

3. **Record what was printed.** Write the run file step 0 named, `.codeo/intake/cleanup/<YYYY-MM-DD>.<login>.md`:
   the lists as printed and the date. Commit it; the commit pushes only your own run files and
   the removal records, never another engineer's, with
   `bash "${CLAUDE_PLUGIN_ROOT}/scripts/intake.sh" commit cleanup "docs(codeo): cleanup record for <date>"`
   and say what `intake.sh` printed.

   **Record a removal the engineer says they did.** When the engineer names issues whose containers
   they removed on the host (`I removed 34 36`), or says they removed every proven one, in which case
   list the proven numbers back and run only for the ones they confirm, run
   `bash "${CLAUDE_PLUGIN_ROOT}/scripts/cleanup.sh" record <N>…` and relay its lines. Then commit with
   `bash "${CLAUDE_PLUGIN_ROOT}/scripts/intake.sh" commit cleanup "docs(codeo): cleanup removals recorded for #<N>…"`
   and relay what `intake.sh` printed. If the commit reports a failure, say so and stop; do not
   retry. A record is the engineer's statement; nothing here verifies that the container is gone, and
   the next run still proves every issue. Never record a number the engineer did not name. Nothing else is written outside the run record and the removal records.

4. **Close.** End with the closing block
   (`${CLAUDE_PLUGIN_ROOT}/docs/handoff.md → Closing block`). When something was proven, or a `leftover` line was printed (an issue that failed only `name` gets one while origin still holds a validly named `codeo-live/<N>/<login>/<machine>` branch or the issue's `codeo-claim/<N>` branch), the next
   goal is those leftovers removed on the host and the next issue started: step 1 is running the
   printed commands on the host (`git status` in each clone first, for a removal command), step 2
   `/codeo:init #<M>`, `<M>` being the next issue to start. When nothing was proven and no `leftover`
   line was printed, the next goal is the loose ends found, and step 1 is `/codeo:triage`.

## Hand-off

`${CLAUDE_PLUGIN_ROOT}/docs/handoff.md` is the protocol; this is this skill's half of it.

- **Reads** `origin`: the base branch's `.codeo/done/` directories, every branch's `.codeo/<N>/`
  listing, issues and pull requests, through the script, and the removal records under `removed/` on `origin/codeo/intake`.
- **Writes** `.codeo/intake/cleanup/` — the run's record and the removal records under `removed/` — committed to `codeo/intake` through
  `intake.sh`, never to the checked-out branch.
- **Never touches** the lock, any dossier, any branch other than `codeo/intake`, issue, board or pull request, or the
  container engine.
- **Hands off to** nobody: the printed commands are the engineer's to run, on the host.

## Non-goals

- Doesn't run a removal command, and doesn't build one.
- Doesn't remove, reset or inspect a clone's working tree: unpushed work is the engineer's to check.
- Doesn't decide an issue is finished on its own say-so; the script's proof is the only evidence.
