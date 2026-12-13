# Issue #382 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/382 |
| Branch | `feat/382-enforce-single-controller-worker-only` |
| Updated | 2026-12-13 |

## Where this stands

The issue, `codeo-serve.sh`, `codeo-pool.sh`, the `codeo` dispatcher, their tests and the pages they
move have been read. The issue settles most of the design; four cases it leaves open are below
(Q1-Q4). No draft is written until they are answered. The calls I made without asking are under
`## Notes`, so they can be corrected in the same pass.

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

### Footprint

```
files:      templates/containers/.devcontainer/**, .devcontainer/codeo, .devcontainer/codeo-serve.sh, .devcontainer/codeo-pool.sh, .devcontainer/codeo.1, .devcontainer/README.md, templates/containers.manifest, tests/serve.test.sh, tests/codeo-pool.test.sh, tests/codeo-command.test.sh, tests/codeo-help.test.sh, docs/troubleshooting.md, docs/uninstalling.md, docs/setting-up.md, changelog.d/382.md, docs/plans/2026-12-13-host-pool-roles-382.md
wiki:       none
exclusive:  none
sequenced:  none
```

## Outcome

_Pending — written at the hand-off._

## Log

- 2026-12-13 — Q1-Q4 raised · cost: codeo 1.1.1 · 2m · fable-5-2 125k in + 1.4M cached / 13k out · time: model 2m13s · tools 0m06s · network 0m00s · engineer 0m00s · idle 0m00s · wall 2m19s · on linux-x86_64
