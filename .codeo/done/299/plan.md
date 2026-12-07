# Issue #299 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/299 |
| Branch | `fix/299-codeo-serve-authorize-refuses-pool` |
| Updated | 2026-12-07 |

## Where this stands

Plan approved and written to `docs/plans/2026-12-07-authorize-records-the-login-299.md` (unstaged). Nothing is open; the next step is `/codeo:implement`.

## Questions

### Q1 — Should `authorize` accept a pool host with no recorded login, or should the pages say `install` comes first?

**Why it matters:** it decides whether the plan changes `codeo-serve.sh`, `codeo-pool.sh` and the
test, or only the pages. What is there today:

- `cmd_authorize` (`.devcontainer/codeo-serve.sh:631`) reads the login from `serve.conf` and
  refuses when there is none. Only `install` writes it, and `install` needs the home image on that
  host and makes a key and a volume there that a pool host never uses.
- The pages disagree with each other. `docs/setting-up.md:104` and `docs/quickstart.md:168` already
  say a pool host needs `codeo serve install` first (written in #286). `.devcontainer/codeo.1:115`
  says "(not `codeo serve install`)". `.devcontainer/README.md` *What `add` needs* does not mention
  a login, and lines 489-490 describe "a machine that was only authorized (a pool host with no
  service of its own)", which the code cannot produce.
- `codeo serve add` runs on the home machine and already knows the caller's GitHub login
  (`caller_login`, `.devcontainer/codeo-pool.sh:121`). It runs `authorize` over the engineer's own
  SSH login, not the restricted key.

**Options:**

- **(a) `add` sends the login, `authorize` records it** (recommended). `add` passes the home
  machine's login as a fourth argument, `authorize <type> <blob> <name> [<login>]`, and
  `authorize` writes it as `owner=` when `serve.conf` has none. A pool host then needs `codeo`,
  `codeo update`, `sshd` and an engine, as the README and the man page say now. The host serves the
  containers of the engineer whose key it authorized, which answers "whose containers". `add`
  refuses a login outside `A-Z a-z 0-9 . _ -` before it goes on the remote command line. The
  argument is optional, so a typed `authorize` with three arguments behaves as today (recorded
  login, or the refusal). `docs/setting-up.md` and `docs/quickstart.md` lose the `install`
  prerequisite; the test at `tests/serve.test.sh:1003` is split into "no login recorded and none
  sent refuses" and "login sent is recorded".
- **(b) `authorize` asks `gh` on the pool host when no login is recorded.** No change to `add`.
  Not recommended: #194 took `gh` out of `authorize` because it does not answer over a
  non-interactive SSH login on macOS (locked keychain), so a Mac pool host would still be refused.
- **(c) Keep the code, fix the pages.** The README's *What `add` needs* gains the prerequisite
  (`codeo home --rebuild` and `codeo serve install` on the host, before `add`, never after), lines
  489-490 are reworded, and the man page drops "(not `codeo serve install`)". The test already
  matches. Smallest change, but every pool host builds a home image and holds an unused key and
  volume only to record a login.

**Answer:**
Go with your picks — option (a), the recommended one. (The engineer's words in the session, "Go with your picks"; recorded here by the skill.)

### Q2 — With (a): the host already records a login and `add` sends a different one. What should `authorize` do?

**Why it matters:** it is the case of a host that ran `install` as one GitHub login and is
enrolled by an engineer signed in as another. The answer sets one branch of `cmd_authorize`, one
test and one sentence in the README and the man page. Skip this when Q1 is not (a).

**Options:**

- **Refuse, naming both logins, and write nothing** (recommended): `serve: this host records
  <recorded> but the key belongs to <sent>: run codeo serve install there as <sent>, or codeo serve
  uninstall first`. `serve.conf` has one `owner=`, so the host can name containers for one login
  only; a silent choice either way starts containers the other engineer's `codeo shell` and
  `codeo rm` cannot find.
- **The recorded login wins**, as today: `authorize` succeeds and the host goes on naming
  containers for the recorded login.
- **The sent login replaces the recorded one.** The host's own service then names containers for
  the new login from that moment.

**Answer:**
Go with your picks — refuse, naming both logins, and write nothing. (The engineer's words in the session, "Go with your picks"; recorded here by the skill.)

### Q3 — #289 changes the same `codeo` dispatcher, man page, manifest, README and test file: proceed beside it, or wait for it?

**Why it matters:** #289 (branch `fix/289-harden-codeo-update-refuse-any`, assignee kbajpai, step
`init`, plan not yet written) lists in its footprint these paths, which this plan also changes:

- `glob:templates/containers/.devcontainer/codeo`
- `glob:templates/containers/.devcontainer/codeo.1`
- `glob:templates/containers.manifest`
- `glob:.devcontainer/codeo`
- `glob:.devcontainer/codeo.1`
- `glob:.devcontainer/README.md`
- `glob:tests/codeo-command.test.sh`

The sentences differ (#289 is about `codeo update`; this plan adds an optional login argument to
`codeo serve authorize` and its help and man page entry), but both give the man page, the `codeo`
template and the manifest their next revision stamp, so the second pull request to merge conflicts
in the stamps, the manifest and the rendered copies whatever the text says. The fix for the second
one is mechanical: rebase, run `bash tools/man-embed.sh`, `bash scripts/containers.sh --stamp` and
`bash scripts/containers.sh --force`. Sequencing would hold this fix behind a workflow that has not
written its plan.

**Options:** *proceed and coordinate* (recommended: the `codeo` and man page task goes last in
this plan, and whichever pull request merges second rebases and re-stamps) · *sequence after #289* ·
*re-scope* (drop the dispatcher and man page changes, which would leave `codeo serve authorize`
unable to take the login the host needs).

**Answer:**
Yes, proceed & coordinate (the engineer's words in the session, for Q3, Q4 and Q5; recorded here by the skill).

### Q4 — #292 changes the same `codeo` dispatcher, man page, manifest, README, test file and setup page: proceed beside it, or wait for it?

**Why it matters:** #292 (branch `fix/292-fix-open-findings-local-build`, assignee kbajpai, step
`init`, plan not yet written) lists in its footprint these paths, which this plan also changes:

- `glob:templates/containers/.devcontainer/codeo`
- `glob:templates/containers/.devcontainer/codeo.1`
- `glob:templates/containers.manifest`
- `glob:.devcontainer/codeo`
- `glob:.devcontainer/codeo.1`
- `glob:.devcontainer/README.md`
- `glob:tests/codeo-command.test.sh`
- `glob:docs/setting-up.md`

#292 is about the local build of the container; its edits to the README and `docs/setting-up.md`
are other sections than the pool paragraph and the *More hosts* paragraph this plan edits. The
stamp and manifest conflict is the same mechanical one as in Q3, and a rebase can now have to
absorb two other workflows' stamps.

**Options:** *proceed and coordinate* (recommended: as for Q3, with the stamping commands run
again after each rebase) · *sequence after #292* · *re-scope* (as for Q3).

**Answer:**
Yes, proceed & coordinate (the engineer's words in the session, for Q3, Q4 and Q5; recorded here by the skill).

### Q5 — #293 changes `docs/setting-up.md` and the manifest: proceed beside it, or wait for it?

**Why it matters:** #293 (branch `fix/293-fix-open-doctor-ruleset-documentation`, assignee
kbajpai, step `plan`, plan file `docs/plans/2026-12-07-open-doctor-ruleset-doc-findings-293.md`
drafted) lists in its footprint two paths this plan also changes:

- `glob:docs/setting-up.md`
- `glob:templates/containers.manifest`

#293's `docs/setting-up.md` edits are about `codeo doctor` and the rulesets, in other paragraphs
than the one this plan rewrites (step 3 of *Running on the host* and the *More hosts* paragraph at
line 104), so a text conflict is unlikely; the manifest line conflict is the mechanical one above.

**Options:** *proceed and coordinate* (recommended) · *sequence after #293* · *re-scope* (drop the
`docs/setting-up.md` task from this plan and let the README and quickstart carry the change).

**Answer:**
Yes, proceed & coordinate (the engineer's words in the session, for Q3, Q4 and Q5; recorded here by the skill).

## Notes

- #291 (open, no branch yet) lists other `authorize` and pool fixes in the same files. It is out
  of scope here, as the issue says.
- Whichever answer Q1 gets, the plan also covers the rendered copies: the template under
  `templates/containers/.devcontainer/`, its stamps and manifest, the embedded man page, and a
  changelog fragment.

## Outcome

**Plan:** `docs/plans/2026-12-07-authorize-records-the-login-299.md`, shape: an executable plan under `docs/plans/` (six tasks, test first, no reference doc: the issue and Q1-Q5 are the design).

**Decisions.**
- Q1: `codeo serve add` sends the caller's GitHub login as an optional fifth word of `codeo serve authorize`; `authorize` records it when the host has none. A pool host then needs `codeo`, `codeo update`, `sshd` and an engine, as the README and man page said; `codeo serve install` is not needed there.
- Q2: a host that records a different login refuses, naming both, and writes nothing.
- Q3-Q5: proceed beside #289, #292 and #293 (shared `codeo` template, man page, manifest, README, `tests/codeo-command.test.sh`, `docs/setting-up.md`); the man page and stamp task is last and the second pull request to merge rebases and re-stamps.

**Rejected.** (b) `authorize` asking `gh` on the pool host: `gh` does not answer over a non-interactive ssh login on macOS (#194). (c) Keeping the code and documenting `install` first: every pool host would build a home image and hold an unused key and volume to record a login. For Q2, letting the recorded login win silently, or letting the sent login replace it.

**Documentation moved.** `.devcontainer/README.md` (*What `add` needs*, *Other things to know*), `docs/setting-up.md` (*More hosts*), `docs/quickstart.md` (host-service paragraph), the man page, the `codeo serve` help, and `changelog.d/299.md`. A test pins one shared sentence in the help, the man page and the README.

**Intake question resolved.** init.md's "which outcome is right" is decided as Q1 (a); the host serves the containers of the login of the engineer whose key it authorized.

### Footprint

```
files:      templates/containers/.devcontainer/codeo-serve.sh, templates/containers/.devcontainer/codeo-pool.sh, templates/containers/.devcontainer/codeo, templates/containers/.devcontainer/codeo.1, templates/containers.manifest, .devcontainer/codeo-serve.sh, .devcontainer/codeo-pool.sh, .devcontainer/codeo, .devcontainer/codeo.1, .devcontainer/README.md, tests/serve.test.sh, tests/codeo-pool.test.sh, tests/codeo-command.test.sh, docs/setting-up.md, docs/quickstart.md, changelog.d/299.md, docs/plans/2026-12-07-authorize-records-the-login-299.md
wiki:       none
exclusive:  none
sequenced:  beside #289 — the codeo dispatcher, man page, manifest, README and tests/codeo-command.test.sh (Q3); beside #292 — the codeo dispatcher, man page, manifest, README, tests/codeo-command.test.sh and docs/setting-up.md (Q4); beside #293 — docs/setting-up.md and the manifest (Q5)
```

## Log

- 2026-12-07 — Q1-Q2 raised · cost: codeo 1.1.0 · 1m · fable-5-2 87k in + 541k cached / 4k out
- 2026-12-07 — Q1-Q2 answered by the engineer in the session ("Go with your picks"); footprint written; overlap raised as Q3-Q5 (#289, #292, #293) · cost: codeo 1.1.0 · 6m · fable-5-2 + sonnet-5-5, see usage.sh
- 2026-12-07 — Q3-Q5 answered (proceed and coordinate); draft plan written to .codeo/299/plan-draft.md for review · cost: codeo 1.1.0 · see usage.sh at the hand-off
- 2026-12-07 — planned: docs/plans/2026-12-07-authorize-records-the-login-299.md · cost: codeo 1.1.0 · 10m · sonnet-5-5 174k in + 4.1M cached / 32k out
