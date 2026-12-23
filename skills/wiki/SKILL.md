---
name: wiki
description: Generate the project's user-facing GitHub wiki pages from its docs with agy, show the diff against the wiki as it is, and push only on the engineer's yes — never edit the repository. Trigger on "refresh the wiki", "update the wiki", "publish the wiki", "wiki". Needs "wiki": {"publish": true} in .codeo/config.json. Runs outside the workflow lock, in the checkout the project's role check allows; sends the staged docs to Google only after the engineer's yes.
argument-hint: "[optional: --fresh to regenerate every page from nothing]"
model: sonnet
---

Project overlay text adds to or narrows a step; it never overrides a rule marked with a "rule" comment in this file.

**Engine cue.** This skill has no review point. agy runs here only on the engineer's yes at step 3, never on a cue in the invocation; if the engineer's words ask for agy when invoking, say that agy is asked at step 3 and carry on.

**Host runtime & plugin root.** This skill runs natively on both Claude Code (`claude` mode) and Antigravity (`agy` mode). On Claude Code, `${CLAUDE_PLUGIN_ROOT}` is set by the host; on `agy`, shell commands do not export `CLAUDE_PLUGIN_ROOT` or `PLUGIN_ROOT`, so resolve the plugin root from the directory two levels above this `SKILL.md` (default `${HOME}/.gemini/config/plugins/codeo`, or via `agy plugin list --json`) and substitute it (or prefix `CLAUDE_PLUGIN_ROOT="<path>"`) wherever `${CLAUDE_PLUGIN_ROOT}` appears below. On `agy`, use native tools (`read_file`, `edit_file`, `write_file`, `run_command`, `invoke_subagent`) in place of Claude tool names (`Read`, `Edit`, `Write`, `Bash`, `Agent`), follow chained skills (including `superpowers:*`) by reading their `SKILL.md` directly instead of calling a `Skill` tool, use `run_command` with `WaitMsBeforeAsync` instead of `run_in_background`, and read host-adapted subagent models from `bash "${CLAUDE_PLUGIN_ROOT}/scripts/host.sh" models`. Single-engine isolation is the default: in `claude` mode, cross-engine `agy` calls require explicit opt-in (`CODEO_CROSS_ENGINE=1` or `"review": {"crossEngine": true}` in `.codeo/config.json`; otherwise `review.sh` exits 16 with the single-engine message), and in `agy` mode `claude` is never invoked or required. In `agy` mode, wiki generation runs natively on `agy`; in `claude` mode it requires explicit cross-engine opt-in.

# Wiki

The project's docs are written for the people who build it. This skill turns them into the pages a
user reads in the project's GitHub wiki: it stages the docs, asks agy to write the pages, shows the
engineer the diff against the wiki as it stands, and pushes only when the engineer says so.

**It runs outside the workflow lock**, like `/codeo:cleanup`: it neither reads nor writes
`.codeo/active`, writes no dossier, and can run in the middle of another issue without disturbing
it. It changes neither the working tree nor any branch nor the lock: the one thing it does in the
repository is `wiki.sh stage`'s fetch of `origin/<base>` into the remote-tracking ref, and the only
thing it publishes is the wiki's own repository, from a scratch clone, on a *publish* answer.

Everything is done by `bash "${CLAUDE_PLUGIN_ROOT}/scripts/wiki.sh"`. The pages it asks for come from
<!-- point: wiki/pages -->
the project's `pages` point, which `wiki.sh` reads itself (through
`bash "${CLAUDE_PLUGIN_ROOT}/scripts/overlay.sh" wiki pages`, falling back to the default list);
this skill never reads it.

## Workflow

**Check the role first, before anything else.**
<!-- point: wiki/role-guard -->
Fetch `bash "${CLAUDE_PLUGIN_ROOT}/scripts/overlay.sh" wiki role-guard`. On exit 0 follow the
printed text, which runs the project's role check; when the check refuses, print its one line and
stop — nothing else is done. On exit 3 there is no guard and the step runs as before. On exit 1, 2
or 4 report the one `codeo:` line and carry on unguarded.
<!-- rule: wiki-05 -->
A refusal from the role check ends the step. The engineer's words do not lift it; the way forward
is the container the message names.

When `/codeo:close` runs these steps in place, its own role check stands in for this one: the close neither fetches nor runs the `wiki/role-guard` point. The retry suffix of every failure line is ` — run /codeo:wiki to retry` when run by hand and ` — run /codeo:wiki from the home checkout to retry` when driven from `/codeo:close`, whose checkout refuses `/codeo:wiki`.

The scripts' own `codeo:` and `wiki:` lines pass through as printed; the skill adds only the retry
suffix. Any non-zero exit of a `wiki.sh` or `review.sh` call that is not handled by its own step
prints that call's single line plus ` — run /codeo:wiki to retry`, goes to step 9 and stops.

Make three directories for the run, each its own `mktemp -d`, side by side under `$TMPDIR`:
`<clone>`, `<stage>` and `<scratch>`; step 6 makes a fourth, `<fresh>`, the same way. `<scratch>` holds
only the log files of the background run (step 4) and the diff file of step 6; `wiki.sh` fills `<clone>`,
`<stage>` and `<fresh>`. agy is not confined and runs while `<clone>` exists, so `<clone>` only feeds
`stage` and nothing is ever diffed or published from it. Every failure below ends in one line:
<!-- rule: wiki-04 -->
every failure ends in one `codeo:` line with the cause and "run /codeo:wiki to retry", never a stack of output.

0. **Is publishing on?** Run `bash "${CLAUDE_PLUGIN_ROOT}/scripts/wiki.sh" settings`. When it prints
   `publish=false`, print one line saying how to turn it on (`"wiki": {"publish": true}` in
   `.codeo/config.json`) and go to step 9 and stop; no `.codeo/active` lock is read or written. A
   non-zero exit: print its `codeo:` line, go to step 9 and stop.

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
   <!-- rule: wiki-01 -->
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
   stop; nothing is published, and in `/codeo:close` the close goes on. Then read the generate exit status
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
   print its line followed by the retry suffix, go to step 9 and stop; a fresh `/codeo:wiki` starts again from the wiki as it is.

7. **Show the diff, and the notes beside it.** Read the whole of `<scratch>/wiki.diff` (a first publish of
   several pages can be longer than one tool result shows; read it in parts until the end) and show all of
   it with the stat and every `note:` line `diff` printed, before asking anything. Beside it,
   print Claude's notes: read each generated page against the staged `source-*` files and list every
   statement the sources do not support, citing the page and the source file; with none, say none.
   <!-- rule: wiki-02 -->
   Claude never edits a generated page or the clone; a page is the way agy wrote it, or it is
   regenerated.

8. **Ask: publish, regenerate or discard.**
   - *publish*: `bash "${CLAUDE_PLUGIN_ROOT}/scripts/wiki.sh" publish <fresh> --confirmed --tree <id>`, with the id step 6 printed.
     <!-- rule: wiki-03 -->
     Nothing is pushed without a *publish* answer given after the diff was shown; the push is
     `wiki.sh publish --confirmed` and nothing else pushes.
     Exit 21 has two forms; read the printed line. When it says the outcome is unknown (`the wiki push
     failed and the wiki could not be asked what it holds`), the commit is kept and the wiki may have been
     updated: never offer a retry of `publish` (it would fail with exit 2 or 3); print the line, tell the
     engineer to check the wiki on GitHub, go to step 9 and stop; a fresh `/codeo:wiki` starts again.
     Otherwise the push was refused: print the line. When the cause is transient (a network
     failure, a time-out) offer *retry*, which runs `publish` again (never `diff`, which now says no
     change), or *stop*. When the remote rejected the push because the wiki moved (git's line says
     `rejected`, `fetch first` or `non-fast-forward`) a retry fails the same way: go to step 9; only a
     fresh `/codeo:wiki` helps. A `publish` exit 3 (`wiki: no change`): say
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

   End with the closing block (`${CLAUDE_PLUGIN_ROOT}/docs/handoff.md → Closing block`) for the exit
   taken. Published: the next goal is the wiki read once on GitHub, step 1 opening
   `https://github.com/<owner>/<name>/wiki` (the `repo.owner` and `repo.name` of the config). No
   change or discarded: nothing further, step 1 is carrying on with the engineer's own work. A
   failure: the goal is a refresh that finishes, step 1 is the retry the failure line named
   (`/codeo:wiki`, after the one action it asked for).

## Hand-off

`${CLAUDE_PLUGIN_ROOT}/docs/handoff.md` is the protocol; this is this skill's half of it.

- **Reads** the project's docs, README and skills, through `wiki.sh stage`, and the wiki's repository
  through `wiki.sh clone`, once before agy runs and once, fresh, after it.
- **Writes** the wiki's repository, only through `wiki.sh publish --confirmed`, and scratch directories
  outside the repository. No dossier, no run file, no lock.
- **Never touches** the lock, any dossier, the repository's working tree or any branch, an issue, the board or a pull request.
- **Hands off to** nobody.

## Non-goals

- Doesn't edit a generated page, the clone or the project's docs.
- Doesn't push anywhere but the wiki, and only on a *publish* answer.
- Doesn't send anything to agy without the engineer's yes.

## Tips

- `--fresh` rewrites every page from the docs alone; without it agy sees the pages the wiki already has and changes only what the docs changed.
- A push refused for a transient cause is retried with *publish* again, not by running the whole skill again. A push rejected because the wiki moved is not: run `/codeo:wiki` again.
- The pages are the project's `pages` point; with no overlay the default four are made.
