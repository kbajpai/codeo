# Issue #570 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/570 |
| Branch | `fix/570-quiet-output-can-hide-real` |
| Updated | 2026-12-23 |

## Where this stands

Round 1 is clear: no blocking finding. Next is `/codeo:close`.

## Questions

### Q1 — #568 (`feat/568-wire-single-engine-host-modes`, kbajpai, `plan`) overlaps on six changed files

**Why it matters:** `overlap.sh` prints, for #568: `.devcontainer/codeo-container.sh`, `.devcontainer/scripts/devcontainer-start.sh`, `docs/troubleshooting.md`, `templates/containers/.devcontainer/codeo-container.sh`, `tests/devcontainer.test.sh`, `tests/host-launch.test.sh`.
**Options:** proceed and coordinate · sequence after #568 · re-scope.

**Answer:**
Proceed and coordinate. (The engineer's answer at `plan.md` Q5, whose globs cover all six paths; copied by `/codeo:qc`, not asked again.)

### Q2 — #571 (`fix/571-timing-sensitive-codeo-go-tests`, kbajpai, `plan`): `glob:changelog.d/571.md`

**Why it matters:** #571's own fragment, matched only by this footprint's `changelog.d/**`.
**Options:** proceed and coordinate · sequence after #571 · re-scope.

**Answer:**
Proceed and coordinate. (The engineer's answer for this pair at #571's `plan.md` Q4, 2026-12-23; copied by `/codeo:qc`, not asked again.)

### Q3 — #572 (`feat/572-mac-check-runs-no-codeo`, kbajpai, `plan`): `changelog.d/570.md`, `glob:changelog.d/**`, `glob:templates/containers.manifest`, `templates/containers.manifest`

**Why it matters:** both may re-stamp the manifest; the fragments are separate files.
**Options:** proceed and coordinate · sequence after #572 · re-scope.

**Answer:**
Proceed and coordinate. (The engineer's answer for this pair at #572's `plan.md` Q7, 2026-12-23, which names the manifest; the changelog lines are each issue's own fragment. Copied by `/codeo:qc`, not asked again.)

## Notes

## Outcome

### Round 1 — 2026-12-23

Graded base: 0bf4a838560d291c63e1e223b77d25bbaa42e555

Head graded: `bc03a75`. `sync-main.sh --abort-on-conflict`: `sync-main: the branch already contains origin/main`. Overlaps: Q1-Q3; `overlap.sh 570` then prints nothing. `overlap.sh --outside 570` prints nothing.

`scope.sh origin/main HEAD`:

```
scope: suite shell needed for unclassified paths:
  .codeo/570/implement.md
  .codeo/570/init.md
  .codeo/570/issue.md
  .codeo/570/plan.md
  changelog.d/570.md
  templates/containers.manifest
  templates/containers/.devcontainer/codeo-container.sh
suite.shell=true
```

**Build:** `true` (the `shell` suite's build) — exit 0.

**Tests:** `bash tests/run.sh` — `all cases passed`, `exit=0 secs=2496` (153 test files).

**Also:** `bash scripts/containers.sh --check` — exit 0, every managed file `ok`.

| Criterion | Verdict | Settled by |
|---|---|---|
| With `docker rm -f`, `docker volume create` or the `chown` exec stubbed to fail after a build, the last stderr line names that step, not a BuildKit line. | met | `t_quiet_failed_rm_names_the_step`, `t_quiet_failed_volume_create_names_the_step`, `t_quiet_failed_chown_names_the_step` in `tests/host-launch.test.sh`; each asserts the exact last line with a non-empty captured log |
| A quiet launcher start where `plugins.sh` fails without a `plugins:` line shows its error, or the TODO says how to see it. | met | `start_plugins_todo_carries_the_last_stderr_line`, `start_plugins_todo_without_stderr_has_no_blank_reason` in `tests/devcontainer.test.sh`; the TODO passes `cap_notices` and `go_notices` by their `: TODO — ` rule |
| The `window-title.sh` TODO is accurate wherever it can print. | met | the line is skipped when `CODEO_CMD_MODE` is set (`devcontainer-start.sh`, step 3b), which both launchers set; `start_cmd_mode_never_lists_the_window_title_todo` |

**Documentation:** `docs/troubleshooting.md` ("printed no build output") and `changelog.d/570.md` describe the change; see G3 for one sentence's scope. `.devcontainer/README.md`'s "Quiet output" paragraph is still true. No other page quotes the changed messages.

**Findings** (independent review: Claude, opus; its assessment "Ready to merge: Yes", Critical none, Important none)

- **G1 — non-blocking, `/codeo:plan`'s.** `devcontainer-start.sh`, the lock TODO's `else` arm: when `plugins.sh` succeeds but `codeo-root.sh` finds no usable root (a wrong `CODEO_ROOT`, another project's registry entry), "run plugins.sh, then re-run" may not help, and `codeo-root.sh`'s own reason is discarded. The earlier wording was wrong here too.
- **G2 — non-blocking, `/codeo:plan`'s.** `docker_step` takes the literal last stderr line: trailing blank lines or a hint block would replace the reason on that line. The step is still named and the reason prints above.
- **G3 — non-blocking, `/codeo:plan`'s.** `docs/troubleshooting.md`: "ends with `codeo-container: could not …`" is literal only for a standalone run, and Docker's reason is added only when Docker prints one.
- **G4 — non-blocking, `/codeo:plan`'s.** The redaction `://[^/]*@` crosses spaces and can cut text out of the plugins TODO; `[^/[:space:]]*` avoids it. The same pattern as `redact_stream`.
- **G5 — non-blocking, `/codeo:plan`'s.** The `mktemp`-failure branch of the plugins step is untested; its TODO then carries no reason, a case the troubleshooting sentence does not mention.

Set aside by the reviewer: `docker run`/`docker start` failures (outside the criteria, unchanged); the three steps exiting 1 rather than Docker's status (the callers read only non-zero); an untracked container after a failed chown (as before); a `plugins:` failure showing twice; real Docker and macOS behaviour (stubs only).

**Seen while building, not a finding on this diff:** one `tests/run.sh` run during `/codeo:implement` failed `codeo-command-go-done-serve.test.sh` with no output; the file is unchanged here, passed alone before and after, and passed in this round's full run. #571 works on that file.

No issue was filed by this pass. Routing: forward; nothing blocking.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-23 — round 1: clear · cost: codeo 1.7.0 · 43m · opus-5-6 414k in + 2.9M cached / 18k out · sonnet-5-6 290k in + 647k cached / 3k out · time: model 42m21s · tools 0m37s · network 0m01s · engineer 0m00s · idle 0m00s · wall 42m59s · on linux-x86_64
