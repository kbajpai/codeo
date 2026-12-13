# Issue #382 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/382 |
| Branch | `feat/382-enforce-single-controller-worker-only` |
| Updated | 2026-12-13 |

## Where this stands

Round 2 is planned (Tasks 8-10 in `docs/plans/2026-12-13-host-pool-roles-382.md`, unstaged) and Q1-Q10 are answered. Nothing is open; the next step is `/codeo:implement`.

## Questions

### Q1 — A worker is asked to `authorize` the key it already holds, under a different name. Refuse, or rename?

**Why it matters:** the issue says `authorize` on a worker is "idempotent only for the same key and
name" and refused for a different controller's key; it does not say what the same key with another
name does. Today that call silently overwrites `name=` in `serve.conf` (`cmd_authorize` →
`write_conf`), and the tracking comment then lists the host under the new name. The answer sets one
branch of `cmd_authorize`, one test and one sentence in the README and man page.

**Options:**

- **(a) Refuse, exit 1, touching nothing** (recommended): `serve: this host is already in the pool
  as <old>: run codeo serve remove <old> on the controller first`. It matches what `codeo serve add`
  already does on the controller for an address that is in the pool under another name, and a
  rename then always goes through `remove` and `add`, so `pool.conf` and `serve.conf` cannot
  disagree.
- **(b) Rename**: keep today's behaviour for the same key, and write the new `name=`.

**Answer:**
Go with your picks — the recommended option: (a) refuse, touching nothing. (The engineer's words in the session, "go with your picks"; recorded here by the skill.)

### Q2 — How should a legacy `serve.conf` that fits neither description in the issue be read?

**Why it matters:** the issue defines the legacy controller (`kind=installed`, or
`serve.known_hosts`) and the legacy worker (`name` other than `local`, neither of those). Two files
that exist in the field fit neither, and the role function has to return something for them; that
decides whether `install` and `authorize` proceed or refuse on such a host.

- **No `name=` at all, no `kind=`, no `serve.known_hosts`.** This is what today's `deauthorize`
  leaves behind (`forget_name` drops the name and keeps the file), so every host removed from a pool
  before this change has it.
- **`name=local`, no `kind=`, no `serve.known_hosts`.** An `install` from before the pool existed
  (the case `need_local_key` in `codeo-pool.sh` already speaks to).

**Options:**

- **(a) Read them by what is still on the host** (recommended). `name=local` → `controller`
  (`install` then records `role=controller` and the host key, as `need_local_key` asks today). No
  name and no `codeo-serve` line for this serve home in `authorized_keys` → `unconfigured`: the file
  is a leftover, and `install` or `authorize` overwrite it. No name but a `codeo-serve` line still
  present → `worker` with no name: `check` prints `role: worker (unnamed)` and fails on the missing
  name, `authorize` with that same key repairs it, `install` is refused pointing at
  `codeo serve uninstall`.
- **(b) Treat anything that is not clearly a controller or a worker as an error**: every guarded
  command exits 1 with `serve.conf is not recognised: run codeo serve uninstall`, and the engineer
  cleans each such host by hand once.

**Answer:**
Go with your picks — the recommended option: (a) read them by what is still on the host. (The engineer's words in the session, "go with your picks"; recorded here by the skill.)

### Q3 — A machine that is already both (installed, then authorized by another controller): what happens to the other controller's key?

**Why it matters:** nothing stops this today, so such machines may exist: `kind=installed`, `name=`
overwritten with a pool name, and two `codeo-serve` lines in `authorized_keys` (its own and the
other controller's). I read it as a `controller` (`kind=installed` wins), and `install` puts
`name=local` back as it does now. But under the new rules `deauthorize` is refused on a controller,
so the other controller's `codeo serve remove` can no longer take its key off, and that key can
still start containers there. The answer decides whether `install`/`check` grow code for it.

**Options:**

- **(a) Report it, do not remove it** (recommended). `serve check` on a controller prints
  `authorized_keys line: present (and <n> other codeo-serve line(s): another controller's key;
  delete it by hand)` and exits 1 for it; the README's *Other things to know* says which line to
  delete. No command deletes a key the engineer did not ask to delete.
- **(b) `install` on a controller removes every `codeo-serve` line that is not its own key.** It
  needs `install` to read its public key back from the volume (as `codeo-pool.sh`'s `public_key`
  does) before it touches `authorized_keys`; more code and one more `docker run`, and the repair is
  one command.
- **(c) Leave it out**: the machine reads as a controller, the stray line is not mentioned, and a
  follow-up issue is filed for it.

**Answer:**
Go with your picks — the recommended option: (a) report it, do not remove it. (The engineer's words in the session, "go with your picks"; recorded here by the skill.)

### Q4 — Should the plan include a live check on a real worker, run by you on your hosts?

**Why it matters:** the acceptance criteria ask for unit tests only, and every task can then be
proved in this container by `bash tests/run.sh`. The bug that started this was seen live on
`studio`, though, and a live task (enrol a worker, run `install` there and see it refused, `check`,
`uninstall`, re-enrol) is the only proof against a real `sshd` and `authorized_keys`. Such a task
runs on your machines, not in this session, so the plan would mark it `Runs on: the engineer's
host`, put it last, and need to know which shell you type in there (bash, zsh, PowerShell) for any
command that cannot be written neutrally.

**Options:** no live task; the unit tests are the proof (recommended, it is what the issue asks) ·
yes, add one as the last task, and name your shell on the controller.

**Answer:**
Go with your picks — the recommended option: No live task; the unit tests are the proof. (The engineer's words in the session, "go with your picks"; recorded here by the skill.)

### Q5 — #364 also changes `glob:docs/setting-up.md`; proceed beside it, sequence after it, or re-scope?

**Why it matters:** `overlap.sh` found `364	glob:docs/setting-up.md`: #364 (`fix/364-fix-github-workflows-qc-verdict`, assignee kbajpai, at step plan (waits on /codeo:implement)) lists `glob:docs/setting-up.md` in its footprint, and so does this plan (Task 6). #364 already records `beside #372` for its troubleshooting edit. Here the page is used only if Task 6 Step 1 finds a sentence that calls `serve install` a step for a pool host, so it may not change at all. Proceeding alongside means whichever pull request merges second rebases and keeps both texts; sequencing means this plan's Task 6 waits for #364 to merge; re-scoping drops that page from Task 6 and moves its sentences into the README only.

**Options:** *proceed and coordinate* · *sequence after #364* · *re-scope*. Recommended: proceed and coordinate: this plan only adds entries to the page, in its own section, so the two edits are separate hunks and a rebase takes both.

**Answer:**
Go with your picks — proceed and coordinate. (The engineer's words in the session, "Go with your picks"; recorded here by the skill.)

### Q6 — #364 also changes `glob:docs/troubleshooting.md`; proceed beside it, sequence after it, or re-scope?

**Why it matters:** `overlap.sh` found `364	glob:docs/troubleshooting.md`: #364 (`fix/364-fix-github-workflows-qc-verdict`, assignee kbajpai, at step plan (waits on /codeo:implement)) lists `glob:docs/troubleshooting.md` in its footprint, and so does this plan (Task 6). Task 6 adds two entries about the role refusals; #364 adds its own entry about the qc-verdict workflow. Proceeding alongside means whichever pull request merges second rebases and keeps both texts; sequencing means this plan's Task 6 waits for #364 to merge; re-scoping drops that page from Task 6 and moves its sentences into the README only.

**Options:** *proceed and coordinate* · *sequence after #364* · *re-scope*. Recommended: proceed and coordinate: this plan only adds entries to the page, in its own section, so the two edits are separate hunks and a rebase takes both.

**Answer:**
Go with your picks — proceed and coordinate. (The engineer's words in the session, "Go with your picks"; recorded here by the skill.)

### Q7 — #372 also changes `glob:docs/troubleshooting.md`; proceed beside it, sequence after it, or re-scope?

**Why it matters:** `overlap.sh` found `372	glob:docs/troubleshooting.md`: #372 (`fix/372-review-sh-tell-agy-staged`, assignee kbajpai, at step plan (waits on /codeo:implement)) lists `glob:docs/troubleshooting.md` in its footprint, and so does this plan (Task 6). Task 6 adds two entries about the role refusals; #372 changes the agy staged-paths entry. Proceeding alongside means whichever pull request merges second rebases and keeps both texts; sequencing means this plan's Task 6 waits for #372 to merge; re-scoping drops that page from Task 6 and moves its sentences into the README only.

**Options:** *proceed and coordinate* · *sequence after #372* · *re-scope*. Recommended: proceed and coordinate: this plan only adds entries to the page, in its own section, so the two edits are separate hunks and a rebase takes both.

**Answer:**
Go with your picks — proceed and coordinate. (The engineer's words in the session, "Go with your picks"; recorded here by the skill.)

### Q8 — #377 also changes `glob:docs/troubleshooting.md`; proceed beside it, sequence after it, or re-scope?

**Why it matters:** `overlap.sh` found `377	glob:docs/troubleshooting.md`: #377 (`feat/377-reduce-token-consumption-accumulated-codeo`, assignee kbajpai, at step init (waits on its plan.md Q6, Q7)) lists `glob:docs/troubleshooting.md` in its footprint, and so does this plan (Task 6). Task 6 adds two entries about the role refusals; #377 has no plan yet, so its edit to the page is a guess. Proceeding alongside means whichever pull request merges second rebases and keeps both texts; sequencing means this plan's Task 6 waits for #377 to merge; re-scoping drops that page from Task 6 and moves its sentences into the README only.

**Options:** *proceed and coordinate* · *sequence after #377* · *re-scope*. Recommended: proceed and coordinate: this plan only adds entries to the page, in its own section, so the two edits are separate hunks and a rebase takes both.

**Answer:**
Go with your picks — proceed and coordinate. (The engineer's words in the session, "Go with your picks"; recorded here by the skill.)

### Q9 — A host with a `codeo-serve` key line and no name: how is it read, and what do `install` and `uninstall` do there?

**Why it matters:** this is what `qc.md` round 4 sent back (F22). Q2's rule reads such a host as an
unnamed worker, and no file on the host separates the three things it can be: a worker whose
`serve.conf` was lost, a controller whose first `serve install` died after writing the key and before
writing `serve.conf` (`add_key_line` runs before `write_conf`), and a controller installed in the one
day before the pool existed (4 to 5 December; no `name`, no `serve.known_hosts`). On the two
controllers, `install` refuses with `run codeo serve remove unnamed on that controller`, `serve add`
says to run `install` first, and `uninstall` takes the worker branch and leaves the private key on
the `codeo-serve-<owner>` volume. The one signal that does separate them is that volume: a controller
has the private key on it, a worker never does.

**Options:**

- **(a) Close the gap at its source, and let the volume settle what is left** (recommended).
  1. `install` records `role=controller` in `serve.conf` *before* it writes the volume and the key
     line, so an install that dies half way leaves a controller that the next `install` completes.
  2. The reading stays as it is (key line and no name is `worker (unnamed)`), because reading it as
     unconfigured would let `install` drop a real controller's key. But on an unnamed worker
     `install` looks at the volume, which it needs Docker and `gh` for anyway: the private key is
     there → this host is a controller, and `install` completes it and writes `serve.conf`; it is not
     there → refuse with advice that works: `this host holds a codeo-serve key and no record of its
     pool: run codeo serve uninstall here, then codeo serve install` (no `remove unnamed`).
  3. `uninstall` on an unnamed worker also removes or empties the volume when Docker and `gh` answer,
     and says the volume was not checked when they do not; it exits 0 either way, so a worker without
     `gh` or Docker is still cleaned. A named worker's `uninstall` is unchanged.
  4. `check` on an unnamed worker gives that same advice.
  `codeo-pool.sh` and the dispatcher keep reading `serve.conf` alone.
- **(b) The same without step 2's volume read:** `install` always refuses on an unnamed worker with
  the uninstall-then-install advice. Simpler by one branch; a half-installed or pre-pool controller
  then needs two commands where (a) needs one, and gets a new key.
- **(c) Accept it as a known limit:** code unchanged, the pages say that a host reading
  `worker (unnamed)` is cleaned with `uninstall`. The private key stays on the volume until the next
  `install`, which QC graded blocking.

**Answer:**
Go with your picks — the recommended option: (a) close the gap at its source, and let the volume settle what is left. (The engineer's words in the session, "go with your picks"; recorded here by the skill.)

### Q10 — Which of round 4's non-blocking findings go into this round?

**Why it matters:** none of them blocks on its own, but the branch is open on the same lines, and
each is a statement that is untrue today. Anything left out is noted for `/codeo:triage`.

**Options:**

- **(a) The three that are one-line corrections** (recommended): the `serve remove` warning says the
  host *refused* when it answered and refused, in place of `did not answer` (F23, the message only);
  `.devcontainer/README.md` drops `sync` from the controller's `serve` commands (F24); the README's
  missing-`serve.conf` sentence says it holds for `install`, `authorize`, `uninstall` and `check`
  only, and its login-mismatch line gives the worker's advice beside the controller's (F25). Left
  out: a command that removes one foreign key from a controller (F23's other half, and F17), and a
  worker's `check` without `gh` (F26; the first plan round left `gh` readiness to #381).
- **(b) None:** only Q9's work; all of F23 to F26 wait for triage.
- **(c) All of them**, including a way for a controller to drop a foreign key and a `gh`-free
  worker `check`. That is new behaviour the issue does not ask for.

**Answer:**
Go with your picks — the recommended option: (a) the three one-line corrections. (The engineer's words in the session, "go with your picks"; recorded here by the skill.)

## Notes

Calls made without asking; say so under any answer above if one is wrong.

- **One pull request.** The role function, the guards, `check`, the pages and the stamp are one
  change; nothing in it is useful merged alone.
- **Where the role is read.** One `machine_role` function, written three times with "keep in step"
  comments (`codeo-serve.sh`, `codeo-pool.sh`, the `codeo` dispatcher), as `valid_pool_name` and
  `serve_suffix` already are: the three files are installed separately and cannot source each other.
  It reads `serve.conf` under `CODEO_SERVE_HOME` (else `CODEO_HOME`, else `~/codeo`): an explicit
  `role=` first, then the legacy rules.
- **What is written.** `install` writes `role=controller` and keeps writing `kind=installed`;
  `authorize` writes `role=worker`. Nothing rewrites a legacy file on read: `check` stays read-only,
  and a legacy host gains `role=` at its next `install` or `authorize`.
- **Where each refusal lives.** `add`, `remove`, `hosts` in `codeo-pool.sh` (so a direct call is
  guarded too); `install`, `authorize`, `deauthorize` in `codeo-serve.sh`; `home`, `go`, `done` in
  the `codeo` dispatcher, before `keychain_check`. `codeo-pool.sh run`, `holder` and `sync`, and
  `codeo issue`, `shell`, `rm`, `list`, `open` are not guarded.
- **`deauthorize`** on `unconfigured` prints `serve: deauthorized` and exits 0 (so the controller's
  `remove` succeeds against a worker already cleaned with `uninstall`); on a worker, a key that has
  no line changes nothing unless no `codeo-serve` line is left, in which case `serve.conf` and
  `docker-config` go.
- **`uninstall` on a worker** removes every `codeo-serve` line of this serve home, `serve.conf` and
  `docker-config`, and calls neither `gh` nor `docker`. On `unconfigured` it behaves as today (it
  still clears a leftover volume).
- **`check` on `unconfigured`** prints `role: unconfigured`, then today's lines, and exits 1 as
  today. On a worker it still asks `gh` for the login match, as the issue lists; `gh` readiness
  itself is #381's.
- **Pages the change moves:** `.devcontainer/README.md` (*A pool of hosts*, *Other things to know*,
  and the `home`/`go`/`done` paragraphs), `docs/troubleshooting.md`, `docs/uninstalling.md`, the man
  page and the `codeo serve` help, plus `changelog.d/382.md`. No wiki module is configured.
- **Overlap.** `inflight.sh` lists #377, #364 and #372, all at `init` with no footprint and
  `changed: none`, so there is nothing to compare yet and no overlap question; `overlap.sh` runs
  again once the footprint is written. #381 and #383 are not in flight.
- No shared environment is configured, and the `skill` exclusive resource is not touched.

## Outcome

| | |
|---|---|
| Plan | `docs/plans/2026-12-13-host-pool-roles-382.md` (unstaged, approved) |
| Shape | an executable plan under `docs/plans/`, seven tasks, no separate reference doc; a Mermaid state diagram of the role transitions in the plan header |
| Result | #382 enforces one controller and worker-only hosts: `unconfigured`, `controller`, `worker` read from `serve.conf` (`role=`, legacy shapes still read), guarded transitions, role-aware `serve check` |

**Decisions.**
- One `machine_role` function written three times (`codeo-serve.sh`, `codeo-pool.sh`, the `codeo` dispatcher), "keep in step" comments, as `valid_pool_name` is. Rejected: one script the others call (the dispatcher tests stub the scripts, and each file is installed separately).
- `install` writes `role=controller` and keeps `kind=installed`; `authorize` writes `role=worker`. Nothing rewrites a legacy file on read.
- Q1: a worker asked to `authorize` its own key under another name is refused. Rejected: rename, which lets `serve.conf` and `pool.conf` disagree.
- Q2: a legacy file is read by what is still on the host (`name=local` is a controller; no name and no key line is unconfigured; no name with a key line is an unnamed worker). Rejected: treat every unrecognised file as an error.
- Q3: `serve check` on a controller reports a second `codeo-serve` line and fails; nothing removes it. Rejected: `install` removing foreign keys, and leaving it unmentioned.
- Q4: unit tests are the proof; no live task on the engineer's host.
- Q5-Q8: proceed beside #364, #372 and #377 on `docs/troubleshooting.md` and `docs/setting-up.md`; the plan only adds entries.
- My own calls: `authorize` refuses the name `local`; `codeo-pool.sh` and the dispatcher read `serve.conf` only, so the unnamed-worker edge is judged by `codeo-serve.sh` alone; `check` prints `role:` right after `platform:`.

**Documentation the plan changes:** `.devcontainer/README.md` (*A pool of hosts*, its command table, *Other things to know*, the `home`/`go`/`done` paragraphs), `docs/troubleshooting.md`, `docs/uninstalling.md`, `docs/setting-up.md` (only if a sentence calls `serve install` a step for a pool host), the man page and the `codeo serve` help, `changelog.d/382.md`. No wiki module.

**Intake questions resolved:** none; `init.md` left none open.

### Round 2 — 2026-12-13
(send-back from qc.md round 4)

| | |
|---|---|
| Plan | `docs/plans/2026-12-13-host-pool-roles-382.md`, its `## Round 2` section (Tasks 8-10; unstaged, approved) |
| Shape | three tasks appended to the existing executable plan, with a Mermaid flowchart of what `install` does on an unnamed worker; no separate reference doc |
| Result | a controller whose `serve.conf` has no name (installed before the pool, or a first `install` that died after the key) is completed by `install` and cleaned by `uninstall`; three untrue statements from round 4 are corrected |

**Decisions.**
- Q9 (a): the reading in `machine_role` does not change (a key line with no name is `worker (unnamed)`, since reading it as unconfigured lets `install` drop a real controller's key). `install` writes `serve.conf` with `role=controller` before the volume and the key line; on an unnamed worker it reads the `codeo-serve-<owner>` volume, which only a controller holds the private key on, and completes the install when the key is there, else refuses with advice that works (`uninstall`, then `install`). `uninstall` on an unnamed worker also clears the volume, and exits 0 without `gh` or Docker. `check` gives the same advice. Rejected: (b) always refusing, which gives a half-installed controller a new key; (c) accepting the limit, which QC graded blocking.
- Q10 (a): the `serve remove` warning, the README's `sync` entry and its missing-`serve.conf` and login-mismatch sentences are corrected. Left out for triage: a command that removes one foreign key from a controller (F23, F17), a worker `check` without `gh` (F26), and a legacy `name=box1` with a stale `serve.known_hosts` (F17).
- `codeo-pool.sh` and the dispatcher keep reading `serve.conf` alone.

**Documentation the round changes:** `.devcontainer/README.md`, `docs/troubleshooting.md`, `docs/uninstalling.md`, `docs/quickstart.md` only if it repeats the old advice. No wiki module.

**Intake questions resolved:** none.

### Footprint

```
files:      templates/containers/.devcontainer/**, .devcontainer/codeo, .devcontainer/codeo-serve.sh, .devcontainer/codeo-pool.sh, .devcontainer/codeo.1, .devcontainer/README.md, templates/containers.manifest, tests/serve.test.sh, tests/codeo-pool.test.sh, tests/codeo-command.test.sh, tests/codeo-help.test.sh, docs/troubleshooting.md, docs/uninstalling.md, docs/setting-up.md, docs/quickstart.md, changelog.d/382.md, docs/plans/2026-12-13-host-pool-roles-382.md
wiki:       none
exclusive:  none
sequenced:  beside #364 — docs/setting-up.md (Q5); beside #364 — docs/troubleshooting.md (Q6); beside #372 — docs/troubleshooting.md (Q7); beside #377 — docs/troubleshooting.md (Q8)
```

## Log

- 2026-12-13 — Q1-Q4 raised · cost: codeo 1.1.1 · 2m · fable-5-2 125k in + 1.4M cached / 13k out · time: model 2m13s · tools 0m06s · network 0m00s · engineer 0m00s · idle 0m00s · wall 2m19s · on linux-x86_64
- 2026-12-13 — plan approved, written to docs/plans/2026-12-13-host-pool-roles-382.md; overlaps raised, Q5-Q8 · cost: codeo 1.1.1 · 6m · sonnet-5-5 189k in + 2.1M cached / 33k out · time: model 3m21s · tools 0m26s · network 0m00s · engineer 2m18s · idle 0m00s · wall 6m05s · on linux-x86_64
- 2026-12-13 — planned: docs/plans/2026-12-13-host-pool-roles-382.md · cost: codeo 1.1.1 · 9m · sonnet-5-5 194k in + 2.8M cached / 37k out · time: model 4m00s · tools 0m21s · network 0m00s · engineer 4m08s · idle 0m00s · wall 8m29s · on linux-x86_64
- 2026-12-13 — Q9-Q10 raised (send-back from qc.md round 4) · cost: codeo 1.1.1 · 1m · fable-5-2 152k in + 505k cached / 6k out · time: model 1m08s · tools 0m03s · network 0m00s · engineer 0m00s · idle 0m00s · wall 1m11s · on linux-x86_64
- 2026-12-13 — planned round 2: docs/plans/2026-12-13-host-pool-roles-382.md (Tasks 8-10) · cost: codeo 1.1.1 · 2m · sonnet-5-5 173k in + 1.9M cached / 13k out · time: · time: model 1m26s · tools 0m15s · network 0m00s · engineer 0m25s · idle 0m00s · wall 2m06s · on linux-x86_64
