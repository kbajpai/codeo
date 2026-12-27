---
name: docs
description: Refresh the project's docs, man pages and user-facing GitHub wiki. Docs and man changes are audited against the code, shown as a diff and opened as a pull request on the engineer's yes; wiki pages are generated from the docs with agy and pushed only on the engineer's yes. Trigger on "refresh the docs", "update the man page", "refresh the wiki", "update the wiki", "publish the wiki". The wiki surface needs "wiki": {"publish": true} in .codeo/config.json. Runs outside the workflow lock, in the checkout the project's role check allows; sends the staged docs to Google only after the engineer's yes.
argument-hint: "[docs] [man] [wiki] [--fresh]"
model: sonnet
---

Project overlay text adds to or narrows a step; it never overrides a rule marked with a "rule" comment in this file.

**Engine cue.** This skill has no review point. agy runs here only on the engineer's yes at wiki step 3, never on a cue in the invocation; if the engineer's words ask for agy when invoking, say that agy is asked at wiki step 3 and carry on.

**Host runtime & plugin root.** This skill runs natively on both Claude Code (`claude` mode) and Antigravity (`agy` mode). On Claude Code, `${CLAUDE_PLUGIN_ROOT}` is set by the host; on `agy`, shell commands do not export `CLAUDE_PLUGIN_ROOT` or `PLUGIN_ROOT`, so resolve the plugin root from the directory two levels above this `SKILL.md` (default `${HOME}/.gemini/config/plugins/codeo`, or via `agy plugin list --json`) and substitute it (or prefix `CLAUDE_PLUGIN_ROOT="<path>"`) wherever `${CLAUDE_PLUGIN_ROOT}` appears below. On `agy`, use native tools (`read_file`, `edit_file`, `write_file`, `run_command`, `invoke_subagent`) in place of Claude tool names (`Read`, `Edit`, `Write`, `Bash`, `Agent`), follow chained skills (including `superpowers:*`) by reading their `SKILL.md` directly instead of calling a `Skill` tool, use `run_command` with `WaitMsBeforeAsync` instead of `run_in_background`, and read host-adapted subagent models from `bash "${CLAUDE_PLUGIN_ROOT}/scripts/host.sh" models`. Single-engine isolation is the default: in `claude` mode, cross-engine `agy` calls require explicit opt-in (`CODEO_CROSS_ENGINE=1` or `"review": {"crossEngine": true}` in `.codeo/config.json`; otherwise `review.sh` exits 16 with the single-engine message), and in `agy` mode `claude` is never invoked or required. In `agy` mode, wiki generation runs natively on `agy`; in `claude` mode it requires explicit cross-engine opt-in.

# Docs

A project's documentation falls behind its code. This skill refreshes up to three surfaces:

- `docs`: `README.md` and the docs directory, checked against the code;
- `man`: the tracked man pages, checked against the CLI's help and source;
- `wiki`: the pages a user reads in the project's GitHub wiki, which agy writes from the docs.

`docs` and `man` are the **repo surfaces**: the session running this skill audits and edits them in a
scratch worktree on a `docs/refresh-<stamp>` branch, and they reach the base branch only as a pull
request (steps R1 to R6). `wiki` publishes to the wiki's own repository (steps 0 to 9).

**It runs outside the workflow lock**, like `/codeo:cleanup`: it neither reads nor writes
`.codeo/active`, writes no dossier, and can run in the middle of another issue without disturbing
it. The home checkout's own tree and branch are never edited. It never commits or pushes to the base
branch, never merges and never applies a queue label.
<!-- rule: docs-06 -->
The repository changes only through a docs branch: the home checkout is never edited, nothing is
committed or pushed to the base branch, and the branch is pushed only after the engineer's yes to the
shown diff.

## Workflow

**Check the role first, before anything else.**
<!-- point: docs/role-guard -->
Fetch `bash "${CLAUDE_PLUGIN_ROOT}/scripts/overlay.sh" docs role-guard`. On exit 0 follow the
printed text, which runs the project's role check; when the check refuses, print its one line and
stop — nothing else is done. On exit 3 there is no guard and the step runs as before. On exit 1, 2
or 4 report the one `codeo:` line and carry on unguarded.
Two refusals are not the overlay's to pass over.
When the check exits 2 with `role: unknown skill 'docs'`,
the project's `role.sh` predates this skill and cannot guard it. Print
`codeo: role.sh predates /codeo:docs — refresh the container files with: bash "${CLAUDE_PLUGIN_ROOT}/scripts/containers.sh" --force (it overwrites a locally edited file, so review its diff first)`
with the plugin root written out, and stop — nothing else is done.
When the check exits 2 with `role: unknown skill '<name>'` for any other name, the overlay checks the
wrong skill. Print
`codeo: .codeo/overlays/docs.md checks the role of '<name>', not docs — change its role check to --check docs`
and stop — nothing else is done.
<!-- rule: docs-05 -->
A refusal from the role check ends the step. The engineer's words do not lift it; the way forward
is the container the message names.

**Then look for the old overlay.** When `.codeo/overlays/wiki.md` exists in the project root, print
`codeo: .codeo/overlays/wiki.md is no longer read — rename it to docs.md (and its role check to --check docs), and refresh the container files`
and stop, before any surface.

**Then read the arguments**: `[docs] [man] [wiki] [--fresh]`. The surfaces named are the ones in
scope, run in the order `docs`, `man`, `wiki`; with none named, all three are. A request in words
names its surface the same way ("update the man page" is `man`, "publish the wiki" is `wiki`).
`--fresh` affects `wiki` only. Words that ask for agy are answered as the engine cue says. Any other
unknown word prints `codeo: unknown word '<word>'; use /codeo:docs [docs] [man] [wiki] [--fresh]` and
stops.

## Repo surfaces

Run R1 to R6 only when `docs` or `man` is in scope. Every git write here is
`docs-branch.sh`'s; its header lists the verbs and exit codes. Never run a raw git write, in
the worktree or anywhere else. Edit with the file tools only: the home checkout's edit guard lets them
write in this worktree. Make `<work>` with `mktemp -d` for the diff and the pull request's body;
both stay outside the worktree, or they would be committed.
`bash "${CLAUDE_PLUGIN_ROOT}/scripts/wiki.sh" clean <work>` runs whenever the repo steps end, whichever
way: after R6, after a failed R1, and when `<wt>` is kept and no retry is still on offer.

R1. **Open the worktree.** Make `<wt>` with `mktemp -d "${TMPDIR:-/tmp}/codeo-docs-wt.XXXXXX"` and run
`bash "${CLAUDE_PLUGIN_ROOT}/scripts/docs-branch.sh" open <wt>`. It branches from `origin/<base>` and
prints `branch=` and `dir=`; `<wt>` is the `dir=` path from here on. When it fails, print its line,
remove the empty directory when it is still there, clean `<work>` and skip the other R steps; the wiki surface still runs.

R2. **Audit the docs** (`docs` in scope). Check `README.md` and the docs directory (the config's
`docsDir`, default `docs`) against the code in `<wt>`. Never the plans directory (the config's `plansDir`, default `docs/plans/`),
`CHANGELOG.md` or `.codeo/`. List each drift with its file and the evidence in the code, then edit it
with the file tools, in `<wt>`. With none, say so.

R3. **Audit the man pages** (`man` in scope). Run
`bash "${CLAUDE_PLUGIN_ROOT}/scripts/docs-branch.sh" manpages <wt>`. When it prints none, print
`codeo: no man pages; skipped` and go on. Else check each listed page against the CLI's help and
source, list each drift with its file and evidence, and edit.
<!-- point: docs/man -->
How generated copies and rebuild commands work here comes from
`bash "${CLAUDE_PLUGIN_ROOT}/scripts/overlay.sh" docs man`: on exit 0 follow the printed text, running
each of its commands as one call of the form `(cd <wt> && <command>)`, so the session's shell
never stays inside `<wt>`; on exit 3 edit the listed pages as they are, there is nothing to rebuild;
on exit 1, 2 or 4 report the one `codeo:` line and do the same.

R4. **Show the diff.** Run
`bash "${CLAUDE_PLUGIN_ROOT}/scripts/docs-branch.sh" diff <wt> <work>/docs.diff`.
A `docs: left on origin:` line is relayed as printed, with or without ignored lines, and does not change where the step goes.
Every `docs: ignored, not in the diff:` line is shown with the diff: an ignore rule matches that file,
so no pull request carries it. Exit 3 (`docs: no change`) with no such line: say there is no drift and
go to R6. With such lines, do not say there is no drift:
say there is nothing a pull request can carry, show the lines and ask whether to discard the worktree
before going to R6; on a no keep `<wt>`, name it and skip to the wiki surface. Exit 0: it prints the stat, a `docs: binary file:` line per binary file
and, last, `tree: <id>`. Read the whole of `<work>/docs.diff` (in parts when it is longer than one tool
result) and show all of it, with the stat and every `docs: binary file:` and
`docs: ignored, not in the diff:` line, before asking anything. Any other exit: print its line, keep
`<wt>`, name it and skip to the wiki surface.

R5. **Ask: open a pull request, revise, or discard.**
- *open a pull request*: write `<work>/body.md` (each drift fixed, with its evidence), then run
  `bash "${CLAUDE_PLUGIN_ROOT}/scripts/docs-branch.sh" publish <wt> --confirmed --tree <id> --title "docs: <what was refreshed>" --body-file <work>/body.md`,
  with the id R4 printed. Only on this yes, given after the diff was shown. On exit 0 relay what it
  printed, the pull request's URL, and go to R6.
  Exit 3: there was nothing to push; relay a `docs: left on origin:` line and go to R6.
  Exit 21 (push failed) or 22 (pushed, but no pull request): print the line, keep `<wt>`, name it, and
  offer to run the same `publish` again. A retry that succeeds goes to R6; with none, keep `<wt>` and go
  to the wiki surface (after exit 22 its skip rule applies).
  Exit 2 saying to run diff again (the worktree changed since the diff was shown, or a commit hook changed what was committed, which is undone): go back to R4 and ask again.
  Any other failure, a commit hook that refused the commit (exit 1) and a branch that moved on origin (exit 2) included: print the line, keep
  `<wt>`, name it and go to the wiki surface.
- *revise*: make the changes with the file tools and go back to R4.
- *discard*: go to R6.

R6. **Remove the worktree**: `bash "${CLAUDE_PLUGIN_ROOT}/scripts/docs-branch.sh" remove <wt>`. It
discards what was not committed, so run it only after a successful publish, a no-change diff or the
engineer's *discard*, also when an earlier publish in this run exited 22;
never straight after exit 21 or 22, another failure or an unanswered question.
Relay a `docs: kept` line and a `docs: left on origin:` line.

Wherever `<wt>` is kept and named, also print the command that removes it later, with the plugin root
written out: `bash "${CLAUDE_PLUGIN_ROOT}/scripts/docs-branch.sh" remove <wt>`, and say that it is
run from the project and discards what is not committed. After exit 22 that command also
names the branch left on origin, with the command that deletes it.

## Wiki surface

Run these only when `wiki` is in scope. Everything is done by
`bash "${CLAUDE_PLUGIN_ROOT}/scripts/wiki.sh"`. The pages it asks for come from
<!-- point: docs/pages -->
the project's `pages` point, which `wiki.sh` reads itself (through
`bash "${CLAUDE_PLUGIN_ROOT}/scripts/overlay.sh" docs pages`, falling back to the default list);
this skill never reads it. The only thing these steps do in the repository is `wiki.sh stage`'s fetch
of `origin/<base>` into the remote-tracking ref, and the only thing they publish is the wiki's own
repository, from a scratch clone, on a *publish* answer.

<!-- rule: docs-07 -->
When this run pushed a docs branch, the wiki is not generated or published.
So when R5 pushed a branch in this run (published, or exit 22), run step 0 and nothing after it.
When step 0 stops the surface (publishing off, or its own failure), its line is the whole wiki result.
Otherwise run none of steps 1 to 9, print
`codeo: wiki not published — the docs pull request is not merged yet; run /codeo:docs wiki after it merges`
and stop the surface. In this case none of the directories below are made, so nothing is cleaned, and
step 0's "go to step 9" does not apply.
When a `docs: left on origin:` line was printed in this run, print instead
`codeo: wiki not published — this run pushed a docs branch and then abandoned it; run /codeo:docs wiki`
and stop the surface the same way.

The scripts' own `codeo:` and `wiki:` lines pass through as printed; the skill adds only the retry
suffix. Any non-zero exit of a `wiki.sh` or `review.sh` call that is not handled by its own step
prints that call's single line plus ` — run /codeo:docs wiki to retry`, goes to step 9 and stops.

Make three directories for the run, each its own `mktemp -d`, side by side under `$TMPDIR`:
`<clone>`, `<stage>` and `<scratch>`; step 6 makes a fourth, `<fresh>`, the same way. `<scratch>` holds
only the log files of the background run (step 4) and the diff file of step 6; `wiki.sh` fills `<clone>`,
`<stage>` and `<fresh>`. agy is not confined and runs while `<clone>` exists, so `<clone>` only feeds
`stage` and nothing is ever diffed or published from it. Every failure below ends in one line:
<!-- rule: docs-04 -->
every wiki failure ends in one `codeo:` line with the cause and "run /codeo:docs wiki to retry", never a stack of output.

0. **Is publishing on?** Run `bash "${CLAUDE_PLUGIN_ROOT}/scripts/wiki.sh" settings`. When it prints
   `publish=false`, print one line saying how to turn it on (`"wiki": {"publish": true}` in
   `.codeo/config.json`) and go to step 9 and stop; no `.codeo/active` lock is read or written. A
   non-zero exit: print its `codeo:` line, go to step 9 and stop. When `wiki` is in scope only because
   no surface was named and publishing is off, that one line is the whole wiki result; the other surfaces
   still run.

1. **Clone the wiki.** `bash "${CLAUDE_PLUGIN_ROOT}/scripts/wiki.sh" clone <clone>`, where `<clone>`
   is a fresh directory made with `mktemp -d`. Exit 20 means the wiki has no repository yet: print
   the one line the script printed, go to step 9 and stop. Any other failure, a wiki that could not be
   reached included (exit 1): report its line, go to step 9 and stop.

2. **Stage the docs.** `bash "${CLAUDE_PLUGIN_ROOT}/scripts/wiki.sh" stage <stage> <clone>`, with
   `--fresh` added when the invocation's argument says it, so every page is written from nothing and
   none is carried over from the wiki. `<stage>` is another `mktemp -d` directory. Relay every
   `left out:` line it prints as printed. When `stage` fails, print its line with the retry suffix,
   go to step 9 and stop.

3. **Offer, and wait for the yes.** Run
   `bash "${CLAUDE_PLUGIN_ROOT}/scripts/wiki.sh" manifest <stage>`, which lists the same files
   `generate` sends (with no current pages when the stage has none), and print what it says. It
   never calls agy: it shows the files and how many bytes go to agy. Say that they go to Google,
   and ask yes or no.
   <!-- rule: docs-01 -->
   The engineer's yes at this offer is the cue to run agy: no yes, no agy call, and a cue in the
   invocation's words is not a yes.
   A no stops here: clean up (step 9) and say agy did not run.

4. **Generate.** Take both baselines before agy starts; a baseline taken after it started cannot show what agy did first. In this order, each its own call:
   1. Run `bash "${CLAUDE_PLUGIN_ROOT}/scripts/wiki.sh" fingerprint <scratch>/fingerprint <stage>`, which writes the file and prints the same lines, the last one the `digest` line: keep the printed lines in context, the digest line included, since agy can reach the file.
   2. Run `sha256sum "${CLAUDE_PLUGIN_ROOT}/scripts/wiki.sh" "${CLAUDE_PLUGIN_ROOT}/scripts/review.sh" "${CLAUDE_PLUGIN_ROOT}/lib/env.sh"`
      (or `shasum -a 256 "${CLAUDE_PLUGIN_ROOT}/scripts/wiki.sh" "${CLAUDE_PLUGIN_ROOT}/scripts/review.sh" "${CLAUDE_PLUGIN_ROOT}/lib/env.sh"`
      in place of `sha256sum` when the latter is missing) directly, not through the script, and keep its output.
   3. Only then run `bash "${CLAUDE_PLUGIN_ROOT}/scripts/wiki.sh" generate <stage>` in the background
      (Bash `run_in_background`), with stdout and stderr redirected to files in `<scratch>`, because it can
      last `review.agy.timeout` + 30 s (630 s by default), longer than the Bash tool's limits.
   4. Wait for the completion notice; never poll or sleep.
   5. Right after `generate` returns, whatever its status, run that same hash command again and compare the two outputs yourself: a difference is exit 22's case, with the line `codeo: agy changed the fingerprint's own scripts outside its scratch copy`.
   6. Check the fingerprint against the lines kept in context:
      `bash "${CLAUDE_PLUGIN_ROOT}/scripts/wiki.sh" fingerprint-check --baseline-text "<the printed lines>" <stage>`.

   Exit 2 there means the baseline was retyped wrongly or is incomplete (its line says which): print it with the retry
   suffix, go to step 9 and stop; do not publish on a baseline that could not be read.
   Exit 22 means agy changed something outside its scratch copy (the repository, its untracked files, its git config or hooks,
   the global git config, the plugin's files, the `.codeo` directory or the staged files). A change the engineer makes in the checkout,
   or an edit of any fingerprinted file, while agy runs reads as agy's change and stops the step the same way:
   do not edit the checkout while it runs. On exit 22 print its one line with the retry suffix, go to step 9 and
   stop; nothing is published. Then read the generate exit status
   and the log. A call that ends without a status, because the tool or the session stopped it, is `timed out`.
   A failure prints `codeo: agy not run: <cause> — <detail>` (exit 10 to 15): print it, once, here (step 9
   does not print it again), and offer *retry* (the same manifest and a fresh yes, back to step 3) or *stop*.

5. **Check the pages.** `bash "${CLAUDE_PLUGIN_ROOT}/scripts/wiki.sh" check <stage>/pages.json`.
   Exit 14 means agy's answer is not usable: print its one line and offer *regenerate* (back to step 3, a
   fresh yes) or *stop*. Any exit other than 14 and 0: the general rule above (line, retry suffix, step 9).

6. **Diff, in a fresh clone.** agy has run since `<clone>` was made and could reach it, so leave `<clone>` alone and clone the wiki again: make `<fresh>` with `mktemp -d` (when a regenerate came back here, remove
   the previous one first, as step 9 does), run `bash "${CLAUDE_PLUGIN_ROOT}/scripts/wiki.sh" clone <fresh>`
   (its failures are step 1's) and then
   `bash "${CLAUDE_PLUGIN_ROOT}/scripts/wiki.sh" diff <stage>/pages.json <fresh> --out <scratch>/wiki.diff`,
   which mirrors the pages into `<fresh>`, prints the stat and writes the whole diff to the file. Its last
   printed line is `tree: <id>`: keep that id for step 8. Every `note:` line it prints (a non-Markdown page
   beside a generated one) is shown to the engineer with the diff. Exit 3,
   `wiki: no change`: say so, clean up (step 9) and stop. Exit 14: as step 5. Any exit other than 14 and 3 (and 0),
   exit 1 included: the general rule above (line, retry suffix, step 9). Exit 2 with `the wiki clone
   moved or the wiki changed since it was cloned` means the wiki is not where the clone was made:
   print its line followed by the retry suffix, go to step 9 and stop; a fresh `/codeo:docs wiki` starts again from the wiki as it is.

7. **Show the diff, and the notes beside it.** Read the whole of `<scratch>/wiki.diff` (a first publish of
   several pages can be longer than one tool result shows; read it in parts until the end) and show all of
   it with the stat and every `note:` line `diff` printed, before asking anything. Beside it,
   print Claude's notes: read each generated page against the staged `source-*` files and list every
   statement the sources do not support, citing the page and the source file; with none, say none.
   <!-- rule: docs-02 -->
   Claude never edits a generated page or the clone; a page is the way agy wrote it, or it is
   regenerated.

8. **Ask: publish, regenerate or discard.**
   - *publish*: `bash "${CLAUDE_PLUGIN_ROOT}/scripts/wiki.sh" publish <fresh> --confirmed --tree <id>`, with the id step 6 printed.
     <!-- rule: docs-03 -->
     Nothing is pushed to the wiki without a *publish* answer given after the diff was shown; the push is
     `wiki.sh publish --confirmed` and nothing else pushes to the wiki.
     Exit 21 has two forms; read the printed line. When it says the outcome is unknown (`the wiki push
     failed and the wiki could not be asked what it holds`), the commit is kept and the wiki may have been
     updated: never offer a retry of `publish` (it would fail with exit 2 or 3); print the line, tell the
     engineer to check the wiki on GitHub, go to step 9 and stop; a fresh `/codeo:docs wiki` starts again.
     Otherwise the push was refused: print the line. When the cause is transient (a network
     failure, a time-out) offer *retry*, which runs `publish` again (never `diff`, which now says no
     change), or *stop*. When the remote rejected the push because the wiki moved (git's line says
     `rejected`, `fetch first` or `non-fast-forward`) a retry fails the same way: go to step 9; only a
     fresh `/codeo:docs wiki` helps. A `publish` exit 3 (`wiki: no change`): say
     there was nothing to push and go to step 9. A `publish` exit 1 (for one, `codeo: cannot commit
     to the wiki clone …`, which carries git's own first line): print its line with the retry suffix and go to step 9;
     it is a failure, not "nothing to push". A `publish` exit 2 (a `--tree` the clone no longer matches included, which means the pages changed after the diff was shown): the same.
   - *regenerate*: append the engineer's notes and Claude's notes to `<stage>/pages.md` under one
     leading line `## Guidance for this regeneration`, each note a line starting with `- ` (a hyphen and a space)
     and none leading with `Name:` text, since `wiki.sh check` reads page names from `pages.md` above that
     heading only; then go back to step 3 with a fresh yes (the manifest is shown again).
   - *discard*: go to step 9.

9. **Clean up, on every exit path.** `bash "${CLAUDE_PLUGIN_ROOT}/scripts/wiki.sh" clean <clone>` and
   `bash "${CLAUDE_PLUGIN_ROOT}/scripts/wiki.sh" clean <stage>` and
   `bash "${CLAUDE_PLUGIN_ROOT}/scripts/wiki.sh" clean <scratch>` and, when step 6 made one,
   `bash "${CLAUDE_PLUGIN_ROOT}/scripts/wiki.sh" clean <fresh>`, whether or not the run succeeded. Report the result in one line: published (the line
   `publish` printed), no change, discarded, or, for a failure, nothing new: the failing step already printed
   its one `codeo:` line (for agy, the line step 4 printed), and it is not printed again.

   When the closing block is due, it is the one under *Closing block* below.

## Closing block

End the run with one closing block (`${CLAUDE_PLUGIN_ROOT}/docs/handoff.md → Closing block`): the
first of these that applies.

- **A failure**: the goal is a refresh that finishes, step 1 is the retry the failure line named
  (`/codeo:docs`, after the one action it asked for), or, for a kept worktree, the path it is at. After exit 22 the branch is pushed: step 1 is opening the pull
  request from the printed URL, step 2 merging it, step 3 `/codeo:docs wiki`
  only when this run printed the wiki not published line. But when a `docs: left on origin:` line was printed, step 1 is instead
  checking that no pull request uses that branch and then
  running the delete command the line gave, and the pull-request steps do not apply; then
  step 2 is /codeo:docs wiki when this run printed either wiki not published line.
- **A pull request was opened**: the next goal is the refresh merged,
  and then in the wiki when this run printed the wiki not published line.
  Step 1 is merging the pull request, through the project's gate where it has one. Step 2 is
  `/codeo:docs wiki` only then, and there is no step 2 otherwise.
- **The wiki was published**: the next goal is the wiki read once on GitHub, step 1 opening
  `https://github.com/<owner>/<name>/wiki` (the `repo.owner` and `repo.name` of the config).
- **No change or discarded**: nothing further, step 1 is carrying on with the engineer's own work. When
  a `docs: left on origin:` line was printed, step 1 is instead checking that no pull request uses that
  branch and then running the delete command the line gave; then
  step 2 is /codeo:docs wiki when this run printed either wiki not published line.

## Hand-off

`${CLAUDE_PLUGIN_ROOT}/docs/handoff.md` is the protocol; this is this skill's half of it.

- **Reads** the project's code, docs, man pages and CLI help in the docs worktree; for the wiki, the
  base branch's docs, README and skills, through `wiki.sh stage`, and the wiki's repository through
  `wiki.sh clone`, once before agy runs and once, fresh, after it.
- **Writes** a docs branch and its pull request, only through `docs-branch.sh`; the wiki's repository,
  only through `wiki.sh publish --confirmed`; and scratch directories outside the repository. No
  dossier, no run file, no lock.
- **Never touches** the lock, any dossier, the home checkout's working tree or branch, the base branch,
  an issue or the board.
- **Hands off to** nobody.

## Non-goals

- Doesn't commit or push to the base branch, merge a pull request or apply a queue label.
- Doesn't edit a generated wiki page or the wiki clone.
- Doesn't push a docs branch or the wiki without a yes given after the diff was shown.
- Doesn't send anything to agy without the engineer's yes.

## Tips

- `--fresh` rewrites every wiki page from the docs alone; without it agy sees the pages the wiki already has and changes only what the docs changed.
- A wiki push refused for a transient cause is retried with *publish* again, not by running the whole skill again. A push rejected because the wiki moved is not: run `/codeo:docs wiki` again.
- The wiki pages are the project's `pages` point; with no overlay the default four are made.
